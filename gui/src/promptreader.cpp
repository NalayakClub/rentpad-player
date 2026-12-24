// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL

#include <promptreader.h>

#include <algorithm>
#include <array>
#include <cmath>
#include <numeric>

namespace prompts {

namespace {

constexpr int N = 24;

struct Shape
{
	const char *button;
	uint8_t pixels[N * N];
};

const Shape shapes[] = {
#include "promptshapes.inc"
};
constexpr size_t ShapeCount = sizeof(shapes) / sizeof(shapes[0]);

using Picture = std::array<float, N * N>;

// Only the inside of the button counts, not what the game shows around it
bool Inside(int i)
{
	const double x = i % N - (N - 1) / 2.0, y = i / N - (N - 1) / 2.0;
	return std::hypot(x, y) <= N * 0.44;
}

// Same brightness and contrast for every picture. False if there's nothing in it.
bool Even(Picture *p, float min_contrast)
{
	double sum = 0.0;
	int count = 0;
	for(int i = 0; i < N * N; i++)
	{
		if(!Inside(i))
			(*p)[static_cast<size_t>(i)] = 0.0f;
		else
		{
			sum += (*p)[static_cast<size_t>(i)];
			count++;
		}
	}
	const float mean = static_cast<float>(sum / count);
	double squares = 0.0;
	for(int i = 0; i < N * N; i++)
	{
		if(!Inside(i))
			continue;
		(*p)[static_cast<size_t>(i)] -= mean;
		squares += (*p)[static_cast<size_t>(i)] * (*p)[static_cast<size_t>(i)];
	}
	if(std::sqrt(squares / count) < min_contrast)
		return false;
	const float length = static_cast<float>(std::sqrt(squares));
	for(float &v : *p)
		v /= length;
	return true;
}

const std::array<Picture, ShapeCount> &Shapes()
{
	static const std::array<Picture, ShapeCount> ready = [] {
		std::array<Picture, ShapeCount> out;
		for(size_t s = 0; s < ShapeCount; s++)
		{
			std::copy(std::begin(shapes[s].pixels), std::end(shapes[s].pixels), out[s].begin());
			Even(&out[s], 0.0f);
		}
		return out;
	}();
	return ready;
}

struct Run
{
	int y, from, to; // to is the last pixel
};

struct Box
{
	int left, top, right, bottom;
};

int Root(std::vector<int> *parent, int i)
{
	while((*parent)[static_cast<size_t>(i)] != i)
	{
		(*parent)[static_cast<size_t>(i)] = (*parent)[static_cast<size_t>((*parent)[static_cast<size_t>(i)])];
		i = (*parent)[static_cast<size_t>(i)];
	}
	return i;
}

// Most of a picture has no white in it. Looks at 32 pixels at once, which the compiler turns into a
// few vector instructions.
inline bool AnyWhite(const uint8_t *line, int step, int white)
{
	uint8_t brightest = 0;
	if(step == 1)
		for(int i = 0; i < 32; i++)
			brightest = std::max(brightest, line[i]);
	else
		for(int i = 0; i < 32; i++)
			brightest = std::max(brightest, line[i * step]);
	return brightest >= white;
}

// The boxes around every group of touching white pixels
std::vector<Box> WhiteGroups(const uint8_t *luma, int width, int height, ptrdiff_t stride, int step, int white)
{
	std::vector<Run> runs;
	std::vector<int> parent;
	size_t above = 0, row = 0; // where the runs of the row above and of this row start
	for(int y = 0; y < height; y++)
	{
		above = row;
		row = runs.size();
		const size_t above_end = row;
		size_t look = above;
		const uint8_t *line = luma + y * stride;
		for(int x = 0; x < width; x++)
		{
			while(x + 32 <= width && !AnyWhite(line + x * step, step, white))
				x += 32;
			while(x < width && line[x * step] < white)
				x++;
			if(x >= width)
				break;
			const int from = x;
			while(x + 1 < width && line[(x + 1) * step] >= white)
				x++;
			const int id = static_cast<int>(runs.size());
			runs.push_back({ y, from, x });
			parent.push_back(id);
			while(look < above_end && runs[look].to < from - 1)
				look++;
			for(size_t i = look; i < above_end && runs[i].from <= x + 1; i++)
				parent[static_cast<size_t>(Root(&parent, static_cast<int>(i)))] = Root(&parent, id);
		}
	}
	std::vector<Box> box(runs.size(), { width, height, -1, -1 });
	for(size_t i = 0; i < runs.size(); i++)
	{
		Box &b = box[static_cast<size_t>(Root(&parent, static_cast<int>(i)))];
		b.left = std::min(b.left, runs[i].from);
		b.right = std::max(b.right, runs[i].to);
		b.top = std::min(b.top, runs[i].y);
		b.bottom = std::max(b.bottom, runs[i].y);
	}
	box.erase(std::remove_if(box.begin(), box.end(), [](const Box &b) { return b.right < 0; }), box.end());
	return box;
}

} // namespace

std::vector<Prompt> Read(const uint8_t *luma, int width, int height, ptrdiff_t stride, int step, int white)
{
	std::vector<Prompt> found;
	if(!luma || width < 64 || height < 64)
		return found;
	// The white ring around a symbol can be a pixel thin and break at one level, so look at two
	std::vector<Box> boxes = WhiteGroups(luma, width, height, stride, step, white);
	const std::vector<Box> darker = WhiteGroups(luma, width, height, stride, step, white * 7 / 8);
	boxes.insert(boxes.end(), darker.begin(), darker.end());
	for(const Box &b : boxes)
	{
		const double w = b.right - b.left + 1, h = b.bottom - b.top + 1;
		if(h < 12 || h < height * 0.016 || h > height * 0.06 || w / h < 0.72 || w / h > 1.42) // L1 and R1 are wider than tall
			continue;

		Picture picture;
		for(int i = 0; i < N * N; i++)
		{
			const double x = std::clamp(b.left + (i % N + 0.5) * w / N - 0.5, 0.0, width - 1.0);
			const double y = std::clamp(b.top + (i / N + 0.5) * h / N - 0.5, 0.0, height - 1.0);
			const int x0 = static_cast<int>(x), y0 = static_cast<int>(y);
			const int x1 = std::min(x0 + 1, width - 1), y1 = std::min(y0 + 1, height - 1);
			const double fx = x - x0, fy = y - y0;
			const auto at = [&](int px, int py) { return static_cast<double>(luma[py * stride + px * step]); };
			picture[static_cast<size_t>(i)] = static_cast<float>(
					(at(x0, y0) * (1 - fx) + at(x1, y0) * fx) * (1 - fy) + (at(x0, y1) * (1 - fx) + at(x1, y1) * fx) * fy);
		}
		if(!Even(&picture, 22.0f))
			continue;

		float best = -1.0f, second = -1.0f;
		size_t which = 0;
		for(size_t s = 0; s < ShapeCount; s++)
		{
			const float score = std::inner_product(picture.begin(), picture.end(), Shapes()[s].begin(), 0.0f);
			if(score > best)
			{
				second = best;
				best = score;
				which = s;
			}
			else
				second = std::max(second, score);
		}
		// On 15 of GTA 6's own pages, at 720p and 1080p, every button scored 0.67 or more
		if(best >= 0.62f && best - second >= 0.12f)
		{
			const Prompt prompt { shapes[which].button, static_cast<float>(b.left + w / 2), static_cast<float>(b.top + h / 2), static_cast<float>(h), best };
			const auto same = std::find_if(found.begin(), found.end(), [&](const Prompt &p) {
				return std::hypot(p.x - prompt.x, p.y - prompt.y) < std::max(p.size, prompt.size) / 2;
			});
			if(same == found.end())
				found.push_back(prompt);
			else if(prompt.score > same->score)
				*same = prompt;
		}
	}
	return found;
}

} // namespace prompts

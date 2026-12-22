// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL
// Standalone tests for finding controller buttons in a picture.

#include <promptreader.h>

#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <random>
#include <string>
#include <vector>

static int failures = 0;
#define CHECK(cond) do { if(!(cond)) { std::fprintf(stderr, "%s:%d: CHECK failed: %s\n", __FILE__, __LINE__, #cond); failures++; } } while(0)

struct Shape { const char *button; uint8_t pixels[24 * 24]; };
static const Shape shapes[] = {
#include "../src/promptshapes.inc"
};

struct Screen
{
	int w, h, step;
	std::vector<uint8_t> pixels;
	std::mt19937 random { 7 };

	// A noisy scene with bright and dark parts
	Screen(int w, int h, int step) : w(w), h(h), step(step), pixels(static_cast<size_t>(w) * h * step)
	{
		for(int y = 0; y < h; y++)
			for(int x = 0; x < w; x++)
				Put(x, y, 110 + 70 * std::sin(x * 0.013) * std::cos(y * 0.017) + static_cast<int>(random() % 25) - 12);
	}
	void Put(int x, int y, double v)
	{
		if(x >= 0 && y >= 0 && x < w && y < h)
			pixels[(static_cast<size_t>(y) * w + x) * step + step - 1] = static_cast<uint8_t>(std::clamp(v, 16.0, 235.0));
	}
	// A white button with a thin dark edge, as games draw them
	void Button(const Shape &shape, double cx, double cy, double size)
	{
		const double r = size / 2;
		for(int y = static_cast<int>(cy - r - 3); y <= cy + r + 3; y++)
			for(int x = static_cast<int>(cx - r - 3); x <= cx + r + 3; x++)
			{
				const double away = std::hypot(x - cx, y - cy);
				if(away > r + 2.5)
					continue;
				double v = 30;
				if(away <= r)
				{
					const int px = std::clamp(static_cast<int>((x - cx + r) / size * 24), 0, 23), py = std::clamp(static_cast<int>((y - cy + r) / size * 24), 0, 23);
					v = 30 + shape.pixels[py * 24 + px] / 255.0 * 200;
				}
				Put(x, y, v + static_cast<int>(random() % 17) - 8);
			}
	}
	std::vector<prompts::Prompt> Read() const { return prompts::Read(pixels.data() + step - 1, w, h, static_cast<ptrdiff_t>(w) * step, step); }
};

static void TestFindsEveryButton()
{
	for(int step : { 1, 2 })
		for(int height : { 720, 1080 })
		{
			Screen screen(height * 16 / 9, height, step);
			const double size = height * 0.028;
			int i = 0;
			for(const auto &shape : shapes)
			{
				screen.Button(shape, 100 + (i % 6) * 150 + 0.4 * i, 120 + (i / 6) * 200 + 0.3 * i, size);
				i++;
			}
			const auto found = screen.Read();
			i = 0;
			for(const auto &shape : shapes)
			{
				const double x = 100 + (i % 6) * 150 + 0.4 * i, y = 120 + (i / 6) * 200 + 0.3 * i;
				int hits = 0;
				for(const auto &p : found)
					if(std::hypot(p.x - x, p.y - y) < 4)
						hits += !std::strcmp(p.button, shape.button) && std::fabs(p.size - size) < 5;
				if(hits != 1)
					std::fprintf(stderr, "%s at %dp, step %d: found %d times\n", shape.button, height, step, hits);
				CHECK(hits == 1);
				i++;
			}
			CHECK(found.size() == sizeof(shapes) / sizeof(shapes[0]));
		}
}

static void TestIgnoresTheRest()
{
	Screen screen(1920, 1080, 1);
	// plain dots, rings and boxes the size of a button
	const Shape blank = [] { Shape s { "", {} }; std::memset(s.pixels, 255, sizeof(s.pixels)); return s; }();
	for(int i = 0; i < 10; i++)
		screen.Button(blank, 100 + i * 90, 300, 24 + i * 3);
	for(int i = 0; i < 10; i++)
		for(int y = 0; y < 30; y++)
			for(int x = 0; x < 30; x++)
				screen.Put(100 + i * 90 + x, 500 + y, x < 3 + i || x > 27 - i ? 230 : 20);
	CHECK(screen.Read().empty());
	CHECK(prompts::Read(nullptr, 1920, 1080, 1920).empty());
}

static void TestIsQuick()
{
	Screen screen(1920, 1080, 1);
	for(uint8_t &p : screen.pixels)
		p = static_cast<uint8_t>(screen.random()); // far worse than any game
	const auto start = std::chrono::steady_clock::now();
	screen.Read();
	const double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - start).count();
	std::printf("worst case %.1f ms\n", ms);
	CHECK(ms < 400);
}

int main()
{
	TestFindsEveryButton();
	TestIgnoresTheRest();
	TestIsQuick();
	if(failures)
	{
		std::fprintf(stderr, "%d check(s) failed\n", failures);
		return 1;
	}
	std::printf("all prompt reader tests passed\n");
	return 0;
}

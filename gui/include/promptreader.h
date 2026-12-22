// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL
// Finds the controller buttons a game draws on screen ("press △"), so the player's own key can be
// shown in their place. Plain C++ so it can be tested on its own.

#ifndef CHIAKI_PROMPTREADER_H
#define CHIAKI_PROMPTREADER_H

#include <cstddef>
#include <cstdint>
#include <vector>

namespace prompts {

struct Prompt
{
	const char *button; // triangle, circle, square, cross, l1, r1, l2, r2, l3, r3, l or r
	float x, y;         // middle, in pixels
	float size;         // height, in pixels
	float score;        // 1 is a perfect match
};

// luma is one byte per pixel, step bytes apart. A pixel counts as white from `white` up.
// Looks for white buttons with a dark symbol, the way GTA 6 and many other games draw them.
std::vector<Prompt> Read(const uint8_t *luma, int width, int height, ptrdiff_t stride, int step = 1, int white = 160);

} // namespace prompts

#endif

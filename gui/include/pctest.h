// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL

// The hidden half of the PC check. RentPad Player starts a copy of itself that shows no window,
// draws a picture and plays a short clip with the same graphics and video code a session uses.
// A driver that crashes takes only that copy down. It reports on stdout, one fact per line:
//
//   gpu <name>        the graphics card that was used
//   picture           a full-size picture was drawn
//   decoder <name>    vulkan, cuda, d3d11va or none
//   video <fps>       the clip played at this speed with the right colours
//   problem <text>    why it stopped, for the log
//   end               everything finished

#ifndef RENTPAD_PCTEST_H
#define RENTPAD_PCTEST_H

#include <QString>

// picture: fast, default or high enlarges a 720p part of the clip that way instead, to compare their speed
// Never returns: closing the drivers down properly is not part of the test.
[[noreturn]] void RunPcTest(const QString &renderer, const QString &decoder, bool read = false, const QString &picture = QString());

#endif

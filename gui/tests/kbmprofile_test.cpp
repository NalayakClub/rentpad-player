// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL

// Standalone tests for the keyboard/mouse profile and aim mapper.

#include <kbmprofile.h>

#include <chiaki/controller.h>

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <initializer_list>
#include <string>
#include <utility>

static int failures = 0;

#define CHECK(cond) do { if(!(cond)) { std::fprintf(stderr, "%s:%d: CHECK failed: %s\n", __FILE__, __LINE__, #cond); failures++; } } while(0)

using namespace kbm;

static void TestDefaultProfileParses()
{
	Profile p = ParseProfile(DefaultProfileText());
	for(const auto &w : p.warnings)
		std::fprintf(stderr, "warning: %s\n", w.c_str());
	CHECK(p.warnings.empty());
	CHECK(p.click_to_capture);
	CHECK(std::fabs(p.aim.look_speed - 1.0) < 1e-9);
	CHECK(!p.Keys(KeySet::Walking).empty());

	bool found_r2_mouse = false, found_cross_space = false;
	for(const auto &b : p.Keys(KeySet::Walking))
	{
		if(b.action == Action::R2 && b.input == "MouseLeft")
			found_r2_mouse = true;
		if(b.action == Action::Cross && b.input == "Space")
			found_cross_space = true;
	}
	CHECK(found_r2_mouse);
	CHECK(found_cross_space);
}

static void TestProfileWarningsAndClamping()
{
	Profile p = ParseProfile(
		"[mouse]\n"
		"look_speed = abc\n"
		"deadzone = 5 ; too big\n"
		"invert_y = yes\n"
		"[bindings]\n"
		"jump = Space\n"
		"Cross = Space ,  Enter\n");
	CHECK(p.warnings.size() == 3);
	CHECK(std::fabs(p.aim.look_speed - 1.0) < 1e-9); // unchanged default
	CHECK(std::fabs(p.aim.deadzone - 0.9) < 1e-9); // clamped
	CHECK(p.aim.invert_y);
	const auto &walking = p.Keys(KeySet::Walking);
	CHECK(walking.size() == 2);
	CHECK(walking[0].action == Action::Cross && walking[0].input == "Space");
	CHECK(walking[1].input == "Enter");
}

static void TestIniSetPreservesComments()
{
	IniDocument doc = IniDocument::Parse("; header\r\n[mouse]\r\n; comment\r\nsensitivity = 0.1\r\n\r\n[bindings]\r\ncross = Space\r\n");
	doc.Set("mouse", "sensitivity", "0.2");
	doc.Set("mouse", "exponent", "1.5");
	doc.Set("general", "click_to_capture", "false");
	std::string out = doc.ToString();
	CHECK(out.find("; header") != std::string::npos);
	CHECK(out.find("; comment") != std::string::npos);
	CHECK(out.find("sensitivity = 0.2") != std::string::npos);
	CHECK(out.find("0.1") == std::string::npos);
	// new key lands inside [mouse], before [bindings]
	CHECK(out.find("exponent = 1.5") < out.find("[bindings]"));
	CHECK(out.find("[general]\nclick_to_capture = false") != std::string::npos);

	IniDocument again = IniDocument::Parse(out);
	CHECK(again.Get("MOUSE", "Sensitivity").value_or("") == "0.2");
	CHECK(again.Get("bindings", "cross").value_or("") == "Space");
}

static void TestAimMapperIdleIsCentered()
{
	AimMapper m;
	int16_t x = 1, y = 1;
	m.Update(0.0, false, &x, &y);
	CHECK(x == 0 && y == 0);
}

// How far a game with a linear stick would turn: the time the stick is held times how far it's pushed
static double Turned(const AimMapper &m, int16_t x, double ms)
{
	const double push = std::fabs(x / 32767.0);
	const double beyond = push <= m.Config().deadzone ? 0.0 : (push - m.Config().deadzone) / (1.0 - m.Config().deadzone);
	return std::pow(beyond, m.Config().curve) * AimMapper::full_speed / m.Config().look_speed * ms;
}

static void TestAimMapperLosesNothing()
{
	// The same 600 counts, slow, normal and faster than the stick can follow, from a slow and a quick mouse
	for(double report_ms : { 1.0, 8.0 })
	{
		for(double per_ms : { 0.25, 2.0, 7.5 })
		{
			AimMapper m;
			double turned = 0.0, to_send = 600.0, waiting = 0.0;
			for(int i = 0; i < 1500; i++)
			{
				const double now = i * 4.0;
				waiting += std::min(per_ms * 4.0, to_send);
				to_send -= std::min(per_ms * 4.0, to_send);
				if(std::fmod(now, std::max(report_ms, 4.0)) < 0.001)
				{
					m.AddDelta(waiting, 0.0);
					waiting = 0.0;
				}
				int16_t x, y;
				m.Update(now, false, &x, &y);
				CHECK(x >= 0 && y == 0);
				turned += Turned(m, x, 4.0);
			}
			if(std::fabs(turned - 600.0) > 18.0)
				std::fprintf(stderr, "report %.0f ms, %.2f counts/ms: turned %.1f of 600\n", report_ms, per_ms, turned);
			CHECK(std::fabs(turned - 600.0) <= 18.0);
		}
	}
}

static void TestAimMapperIsSteady()
{
	// A 125 Hz mouse moving evenly must not make the camera stutter
	AimMapper m;
	int low = 32767, high = 0;
	for(int i = 0; i < 300; i++)
	{
		if(i % 2 == 0)
			m.AddDelta(12.0, 0.0);
		int16_t x, y;
		m.Update(i * 4.0, false, &x, &y);
		if(i > 60)
		{
			low = std::min<int>(low, x);
			high = std::max<int>(high, x);
		}
	}
	CHECK(low > 0 && high < low * 1.25);
}

static void TestAimMapperFlickEnds()
{
	AimMapper m;
	m.AddDelta(100000.0, 100000.0);
	int16_t x, y;
	m.Update(0.0, false, &x, &y);
	CHECK(std::fabs(std::hypot(x, y) / 32767.0 - 1.0) < 0.001 && x == y);
	int i = 1;
	for(; i < 1000 && (x || y); i++)
		m.Update(i * 4.0, false, &x, &y);
	CHECK(i * 4.0 < 320.0);
}

static void TestAimMapperTurnsBackAtOnce()
{
	AimMapper m;
	int16_t x, y;
	m.AddDelta(500.0, 0.0);
	m.Update(0.0, false, &x, &y);
	CHECK(x > 0);
	m.AddDelta(-5.0, 0.0);
	m.Update(4.0, false, &x, &y);
	CHECK(x < 0);
}

static void TestAimMapperInvertAndAim()
{
	AimConfig c;
	c.invert_y = true;
	AimMapper m;
	m.Configure(c);
	int16_t x, y, ax, ay;
	m.AddDelta(0.0, 10.0);
	m.Update(0.0, false, &x, &y);
	CHECK(x == 0 && y < 0);
	m.AddDelta(0.0, 10.0);
	m.Update(4.0, false, &x, &y);
	CHECK(y < 0);
	m.Reset();
	m.AddDelta(0.0, 10.0);
	m.Update(100.0, true, &ax, &ay);
	CHECK(ay < 0 && ay > y); // aiming is slower
}

static void TestUpgrade()
{
	const std::string old = "[general]\nclick_to_capture = false\n[mouse]\nsensitivity = 0.2\nsmoothing_ms = 12\ninvert_y = true\n[bindings]\nl1 = X\ncross =\ncircle = Ctrl, H\n";
	CHECK(NeedsUpgrade(old));
	const std::string text = UpgradeProfile(old, Layout::Gta);
	CHECK(!NeedsUpgrade(text) && !NeedsUpgrade(DefaultProfileText(Layout::Gta)));
	const Profile p = ParseProfile(text, Layout::Gta);
	CHECK(p.warnings.empty());
	CHECK(p.aim.invert_y && !p.click_to_capture && p.aim.look_speed == 1.0);
	int l1 = 0, cross = 0, circle = 0, two_sticks = 0, driving_r2 = 0;
	for(const auto &b : p.Keys(KeySet::Walking))
	{
		l1 += b.action == Action::L1 && b.input == "X";
		cross += b.action == Action::Cross;
		circle += b.action == Action::Circle;
		two_sticks += b.action == Action::TwoSticks;
	}
	for(const auto &b : p.Keys(KeySet::Driving))
		driving_r2 += b.action == Action::R2 && b.input == "W";
	CHECK(l1 == 1 && cross == 0 && circle == 2 && two_sticks == 0 && driving_r2 == 1);
}

static void TestComputePad()
{
	std::array<bool, ActionCount> held {};
	auto set = [&](Action a, bool v) { held[static_cast<size_t>(a)] = v; };

	PadOutput o = ComputePad(held, 0.5);
	CHECK(o.buttons == 0 && o.left_x == 0 && o.left_y == 0 && o.l2 == 0);

	set(Action::Cross, true);
	set(Action::R2, true);
	set(Action::LsUp, true);
	o = ComputePad(held, 0.5);
	CHECK(o.buttons == CHIAKI_CONTROLLER_BUTTON_CROSS);
	CHECK(o.r2 == 0xff && o.l2 == 0);
	CHECK(o.left_y == -32767 && o.left_x == 0);

	// opposite keys cancel out instead of "last key wins"
	set(Action::LsLeft, true);
	set(Action::LsRight, true);
	o = ComputePad(held, 0.5);
	CHECK(o.left_x == 0 && o.left_y == -32767);

	// diagonal is normalized
	set(Action::LsLeft, false);
	o = ComputePad(held, 0.5);
	CHECK(std::fabs(std::hypot(o.left_x / 32767.0, o.left_y / 32767.0) - 1.0) < 0.001);

	// walk modifier scales the left stick
	set(Action::LsRight, false);
	set(Action::Walk, true);
	o = ComputePad(held, 0.5);
	CHECK(std::abs(o.left_y + 16384) <= 1);
}

static bool Has(const Profile &p, KeySet set, Action action, const std::string &input)
{
	for(const auto &b : p.Keys(set))
		if(b.action == action && b.input == input)
			return true;
	return false;
}

static void TestLayouts()
{
	for(Layout layout : { Layout::Standard, Layout::Gta })
	{
		Profile p = ParseProfile(DefaultProfileText(layout), layout);
		for(const auto &w : p.warnings)
			std::fprintf(stderr, "warning: %s\n", w.c_str());
		CHECK(p.warnings.empty());
		CHECK(p.triangle_leaves_vehicle == (layout == Layout::Gta));
		for(size_t i = 0; i < KeySetCount; i++)
		{
			const auto &keys = p.sets[i];
			if(static_cast<KeySet>(i) == KeySet::Flying && layout == Layout::Standard)
			{
				CHECK(keys.empty());
				continue;
			}
			// every button can be reached, and no key does two things
			for(size_t a = 0; a < ActionCount; a++)
			{
				bool found = false;
				for(const auto &b : keys)
					found = found || static_cast<size_t>(b.action) == a;
				if(!found && !(layout == Layout::Standard && static_cast<Action>(a) == Action::FlyingKeys))
				{
					std::fprintf(stderr, "[%s] nothing does %s\n", KeySetSection(static_cast<KeySet>(i)), ActionName(static_cast<Action>(a)));
					failures++;
				}
			}
			for(size_t x = 0; x < keys.size(); x++)
				for(size_t y = x + 1; y < keys.size(); y++)
					CHECK(keys[x].input != keys[y].input);
		}
		CHECK(Has(p, KeySet::Driving, Action::R2, "W"));
		CHECK(Has(p, KeySet::Driving, Action::L2, "S"));
	}
}

static std::array<bool, ActionCount> Holding(std::initializer_list<Action> actions)
{
	std::array<bool, ActionCount> held {};
	for(Action a : actions)
		held[static_cast<size_t>(a)] = true;
	return held;
}

static void TestFlightStick()
{
	FlightStick s;
	PadOutput out;
	// a tap is a small pull, holding it pulls all the way
	for(int i = 0; i < 20; i++)
		s.Update(4.0, Holding({ Action::LsDown }), 0.006, 0.45);
	CHECK(s.Y() > 0.1 && s.Y() < 0.3 && s.X() == 0.0);
	for(int i = 0; i < 100; i++)
		s.Update(4.0, Holding({ Action::LsDown }), 0.006, 0.45);
	s.Output(&out, 0.12);
	CHECK(s.Y() == 1.0 && out.left_y == 32767 && out.left_x == 0);
	for(int i = 0; i < 50; i++)
		s.Update(4.0, Holding({}), 0.006, 0.45);
	s.Output(&out, 0.12);
	CHECK(s.Y() == 0.0 && out.left_y == 0);

	// pulling the mouse back climbs, and keeps climbing for a while after the hand stops
	s.AddMouse(0.0, 120.0);
	s.Update(4.0, Holding({}), 0.006, 0.45);
	CHECK(s.Y() > 0.65 && s.Y() < 0.8);
	for(int i = 0; i < 125; i++)
		s.Update(4.0, Holding({}), 0.006, 0.45);
	CHECK(s.Y() > 0.35);
	for(int i = 0; i < 1000; i++)
		s.Update(4.0, Holding({}), 0.006, 0.45);
	CHECK(s.Y() == 0.0);
	s.AddMouse(-9000.0, 0.0);
	s.Update(4.0, Holding({}), 0.006, 0.45);
	s.Output(&out, 0.12);
	CHECK(out.left_x == -32767);
	s.Reset();
	for(int i = 0; i < 200; i++)
		s.Update(4.0, Holding({ Action::LsDown, Action::Walk }), 0.006, 0.45);
	CHECK(std::fabs(s.Y() - 0.45) < 1e-9);
}

// Plays R2 trigger types over time, as { from this ms, type }, and says which keys were on at the end
static KeySet Guess(VehicleGuess *g, KeySet now, double *clock, std::initializer_list<std::pair<double, int>> steps)
{
	for(const auto &[ms, type] : steps)
		for(const double until = *clock + ms; *clock < until; *clock += 4.0)
			now = g->Update(*clock, type, now);
	return now;
}

static void TestVehicleGuess()
{
	VehicleGuess g;
	double clock = 0.0;
	KeySet now = KeySet::Walking;
	// Taken from a real GTA 6 session: a gun drawn and put away, then into a car
	now = Guess(&g, now, &clock, { { 9000, 0x05 }, { 20000, 0x25 }, { 4000, 0x05 }, { 124, 0x21 }, { 1400, 0x05 }, { 840, 0x21 }, { 5600, 0x05 } });
	CHECK(now == KeySet::Walking);
	now = Guess(&g, now, &clock, { { 1100, 0x21 } });
	CHECK(now == KeySet::Driving);
	// changing gear
	now = Guess(&g, now, &clock, { { 8000, 0x21 }, { 42, 0x05 }, { 80, 0x21 }, { 160, 0x05 }, { 1700, 0x21 }, { 620, 0x05 }, { 14000, 0x21 } });
	CHECK(now == KeySet::Driving);
	// getting out with Triangle while the pedal is still there for a moment
	g.PlayerChose();
	now = Guess(&g, KeySet::Walking, &clock, { { 1200, 0x21 }, { 620, 0x05 }, { 3000, 0x21 }, { 1600, 0x05 } });
	CHECK(now == KeySet::Walking);
	// the next car, then thrown out with a gun in hand
	now = Guess(&g, now, &clock, { { 1100, 0x21 } });
	CHECK(now == KeySet::Driving);
	// letting go of the mouse and taking it back starts the clock again
	g.ClockRestarted();
	clock = 0.0;
	now = Guess(&g, now, &clock, { { 500, 0x21 } });
	CHECK(now == KeySet::Driving);
	now = Guess(&g, now, &clock, { { 500, 0x25 } });
	CHECK(now == KeySet::Walking);
	// driving and flying keys the player turned on stay on: planes, boats and bicycles have no pedal
	g.PlayerChose();
	CHECK(Guess(&g, KeySet::Driving, &clock, { { 60000, 0x05 } }) == KeySet::Driving);
	CHECK(Guess(&g, KeySet::Flying, &clock, { { 60000, 0x05 }, { 3000, 0x21 } }) == KeySet::Flying);
}

static void TestOldFlyingKeysAreReplaced()
{
	std::string text = DefaultProfileText(Layout::Gta);
	const auto put = [&text](const std::string &from, const std::string &to) {
		const size_t at = text.rfind(from);
		CHECK(at != std::string::npos);
		text.replace(at, from.size(), to);
	};
	put("ls_up = Ctrl, Up, 8", "ls_up = Up, 8");
	put("ls_down = Space, Down, 5", "ls_down = Down, 5");
	put("r1 = MouseLeft\n", "r1 = MouseLeft, Space\n");
	put("look_speed = 1\n", "look_speed = 1.6\n");
	CHECK(NeedsUpgrade(text));
	const std::string after = UpgradeProfile(text, Layout::Gta);
	CHECK(!NeedsUpgrade(after));
	const Profile p = ParseProfile(after, Layout::Gta);
	CHECK(p.warnings.empty());
	CHECK(Has(p, KeySet::Flying, Action::LsDown, "Space") && Has(p, KeySet::Flying, Action::LsDown, "Down"));
	CHECK(Has(p, KeySet::Flying, Action::LsUp, "Ctrl") && !Has(p, KeySet::Flying, Action::R1, "Space"));
	CHECK(std::fabs(p.aim.look_speed - 1.6) < 1e-9 && p.auto_keys && p.fly_with_mouse);
	// keys the player chose for flying are left alone
	put("ls_down = Down, 5", "ls_down = Down, Shift");
	CHECK(!NeedsUpgrade(text));
}

static void TestOlderFileGetsNewKeys()
{
	// X is taken and Cross was cleared on purpose, so neither may come back
	Profile p = ParseProfile("[bindings]\nl1 = x\ncross =\n", Layout::Gta);
	CHECK(Has(p, KeySet::Walking, Action::L1, "x"));
	CHECK(!Has(p, KeySet::Walking, Action::L1, "Tab"));
	CHECK(!Has(p, KeySet::Walking, Action::TwoSticks, "X"));
	CHECK(!Has(p, KeySet::Walking, Action::Cross, "Space"));
	CHECK(Has(p, KeySet::Walking, Action::DrivingKeys, "T"));
	CHECK(Has(p, KeySet::Driving, Action::R2, "W"));
}

static void TestFocusPressesBothSticks()
{
	std::array<bool, ActionCount> held {};
	held[static_cast<size_t>(Action::Focus)] = true;
	CHECK(ComputePad(held, 0.5).buttons == (CHIAKI_CONTROLLER_BUTTON_L3 | CHIAKI_CONTROLLER_BUTTON_R3));
	held[static_cast<size_t>(Action::Focus)] = false;
	held[static_cast<size_t>(Action::DrivingKeys)] = held[static_cast<size_t>(Action::TwoSticks)] = true;
	CHECK(ComputePad(held, 0.5).buttons == 0);
}

static void TestStickPair()
{
	std::array<bool, ActionCount> held {};
	auto set = [&](Action a, bool v) { held[static_cast<size_t>(a)] = v; };
	StickPair s;
	CHECK(!s.Update(4.0, held, 0.006));

	// starting a car: left stick right, right stick left, both at once
	set(Action::LsRight, true);
	for(int i = 0; i < 120; i++)
	{
		s.AddMouse(-3.0, 0.0);
		s.Update(4.0, held, 0.006);
	}
	CHECK(s.LeftX() > 0.999 && std::fabs(s.LeftY()) < 0.001);
	CHECK(s.RightX() < -0.999);

	// let go: they stay where they were put
	set(Action::LsRight, false);
	CHECK(!s.Update(4.0, held, 0.006));
	PadOutput o;
	s.Output(&o);
	CHECK(o.left_x == 32767 && o.right_x == -32767);

	// a short tap turns the stick a little and keeps it on the edge
	set(Action::LsUp, true);
	for(int i = 0; i < 15; i++)
		s.Update(4.0, held, 0.006);
	const double degrees = std::atan2(-s.LeftY(), s.LeftX()) * 57.2958;
	CHECK(degrees > 4.0 && degrees < 15.0);
	CHECK(std::fabs(std::hypot(s.LeftX(), s.LeftY()) - 1.0) < 0.001);
	set(Action::LsUp, false);

	// circling the mouse takes the right stick all the way around
	bool seen[4] = {};
	for(int i = 0; i < 400; i++)
	{
		const double angle = i * 3.14159265 * 2 / 200;
		s.AddMouse(-std::sin(angle) * 12.0, std::cos(angle) * 12.0);
		s.Update(4.0, held, 0.006);
		if(i >= 200)
		{
			seen[0] = seen[0] || s.RightX() > 0.9;
			seen[1] = seen[1] || s.RightX() < -0.9;
			seen[2] = seen[2] || s.RightY() > 0.9;
			seen[3] = seen[3] || s.RightY() < -0.9;
		}
	}
	CHECK(seen[0] && seen[1] && seen[2] && seen[3]);
}

int main()
{
	TestDefaultProfileParses();
	TestProfileWarningsAndClamping();
	TestIniSetPreservesComments();
	TestAimMapperIdleIsCentered();
	TestAimMapperLosesNothing();
	TestAimMapperIsSteady();
	TestAimMapperFlickEnds();
	TestAimMapperTurnsBackAtOnce();
	TestAimMapperInvertAndAim();
	TestUpgrade();
	TestComputePad();
	TestLayouts();
	TestOlderFileGetsNewKeys();
	TestFocusPressesBothSticks();
	TestStickPair();
	TestFlightStick();
	TestVehicleGuess();
	TestOldFlyingKeysAreReplaced();
	if(failures)
	{
		std::fprintf(stderr, "%d check(s) failed\n", failures);
		return EXIT_FAILURE;
	}
	std::printf("kbmprofile tests passed\n");
	return EXIT_SUCCESS;
}

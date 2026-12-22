// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL

// Keyboard + mouse ("KBM") profile and mouse-to-stick aim mapping.
// Pure C++ (no Qt) so that the logic can be unit tested on its own.

#ifndef CHIAKI_KBMPROFILE_H
#define CHIAKI_KBMPROFILE_H

#include <array>
#include <cstdint>
#include <deque>
#include <optional>
#include <string>
#include <vector>

namespace kbm
{

enum class Action
{
	Cross, Circle, Square, Triangle,
	L1, R1, L2, R2, L3, R3,
	Options, Create, Touchpad, PS,
	DpadUp, DpadDown, DpadLeft, DpadRight,
	LsUp, LsDown, LsLeft, LsRight,
	RsUp, RsDown, RsLeft, RsRight,
	Walk,
	Focus,       // L3 and R3 together
	TwoSticks,   // turns "both sticks" on or off, see StickPair
	DrivingKeys, // changes to the driving keys and back
	FlyingKeys,
	Count
};

constexpr size_t ActionCount = static_cast<size_t>(Action::Count);

// One key can't mean the same thing on foot and in a car: W walks there and is the R2 trigger here.
// So there is a set of keys for each, and the player changes over with a key.
enum class KeySet { Walking, Driving, Flying };
constexpr size_t KeySetCount = 3;
const char *KeySetSection(KeySet set); // its section in the profile file

// Which keys a game starts out with
enum class Layout { Standard, Gta };

const char *ActionName(Action action);
std::optional<Action> ParseActionName(const std::string &name);

// Minimal INI document that keeps comments and layout when a value is changed.
class IniDocument
{
	public:
		static IniDocument Parse(const std::string &text);
		std::optional<std::string> Get(const std::string &section, const std::string &key) const;
		// All key/value pairs of a section, in file order.
		std::vector<std::pair<std::string, std::string>> Entries(const std::string &section) const;
		void Set(const std::string &section, const std::string &key, const std::string &value);
		std::string ToString() const;

	private:
		struct Line
		{
			std::string raw;
			std::string section; // section this line belongs to (lower-case)
			std::string key;     // lower-case, empty if not a key/value line
			std::string value;
		};
		std::vector<Line> lines;
};

struct AimConfig
{
	// The camera follows the mouse: twice the distance turns twice as far, slow or fast. The right
	// stick can only ask for a turning speed, so this picks the speed that catches up with the mouse.
	double look_speed = 1.0;
	// Compared with look_speed, while L2 aims
	double aim_speed = 0.7;
	// About how long the camera takes to catch up. Mice report 125 to 1000 times a second, and this
	// evens that out: without it a 125 Hz mouse makes the camera stutter.
	double smooth_ms = 20.0;
	// Where the game starts to notice the stick
	double deadzone = 0.12;
	// Games turn slower than the stick says for small moves. 1.0 is a game with a linear stick.
	double curve = 1.25;
	double max_output = 1.0;
	double y_scale = 1.0;
	bool invert_y = false;
	// Left stick deflection while the "walk" modifier is held.
	double walk_scale = 0.45;
	// How often the stick is recomputed while capturing (ms).
	double update_interval_ms = 4.0;
	// Stick travel per mouse count when both sticks are moved at once
	double PairGain() const { return look_speed * 0.006; }
};

struct Binding
{
	std::string input; // key or mouse input name as written in the profile, e.g. "W", "MouseLeft"
	Action action;
};

struct Profile
{
	AimConfig aim;
	bool click_to_capture = true;
	// In a vehicle, Triangle gets out: go back to the walking keys by itself
	bool triangle_leaves_vehicle = false;
	// Picks the driving keys when the game stiffens the triggers the way it does in a car
	bool auto_keys = false;
	// With the flying keys the mouse is the plane's stick instead of the camera
	bool fly_with_mouse = true;
	std::array<std::vector<Binding>, KeySetCount> sets;
	const std::vector<Binding> &Keys(KeySet set) const { return sets[static_cast<size_t>(set)]; }
	std::vector<std::string> warnings;
};

Profile ParseProfile(const std::string &text);
// Also adds the layout's own keys for buttons the file says nothing about (a file from an older
// version), as long as the key isn't already used for something else.
Profile ParseProfile(const std::string &text, Layout layout);
const char *DefaultProfileText(Layout layout = Layout::Standard);
// A file from before look_speed, with the same keys and the new mouse settings
bool NeedsUpgrade(const std::string &text);
std::string UpgradeProfile(const std::string &text, Layout layout);

// Turns mouse movement into a right stick position, without losing any of it: what the stick can't
// turn right away is caught up with straight after.
class AimMapper
{
	public:
		// Mouse counts per millisecond that need the stick pushed all the way, at look speed 1
		static constexpr double full_speed = 5.0;
		// A flick is caught up with for this long at most, so the camera never keeps drifting
		static constexpr double max_behind_ms = 150.0;

		void Configure(const AimConfig &config) { this->config = config; }
		const AimConfig &Config() const { return config; }
		void AddDelta(double dx, double dy) { new_x += dx; new_y += dy; }
		void Reset() { new_x = new_y = behind_x = behind_y = 0.0; last_ms = -1.0; }
		// now_ms must be monotonic. Returns stick values in [-32767, 32767], +y = down.
		void Update(double now_ms, bool aiming, int16_t *out_x, int16_t *out_y);

	private:
		AimConfig config;
		double new_x = 0.0, new_y = 0.0;       // moved since the last update
		double behind_x = 0.0, behind_y = 0.0; // moved, but not turned yet
		double last_ms = -1.0;
};

// Controller output computed from held actions. Field semantics match ChiakiControllerState.
struct PadOutput
{
	uint32_t buttons = 0;
	uint8_t l2 = 0, r2 = 0;
	int16_t left_x = 0, left_y = 0, right_x = 0, right_y = 0;
};

// Both sticks at once, staying where they are put. Starting a car in GTA 6 means holding each stick
// at its own angle, which four direction keys can't do. Here the keys push the left stick and the
// mouse pushes the right one, and pushing along the edge turns it.
class StickPair
{
	public:
		void Reset() { *this = StickPair(); }
		void AddMouse(double dx, double dy) { mouse_x += dx; mouse_y += dy; }
		// Returns true if a stick moved. mouse_gain is stick travel per mouse count.
		bool Update(double dt_ms, const std::array<bool, ActionCount> &held, double mouse_gain);
		void Output(PadOutput *out) const;
		double LeftX() const { return left_x; }
		double LeftY() const { return left_y; }
		double RightX() const { return right_x; }
		double RightY() const { return right_y; }

	private:
		double left_x = 0.0, left_y = 0.0, right_x = 0.0, right_y = 0.0;
		double mouse_x = 0.0, mouse_y = 0.0;
};

// The left stick of a plane. Keys lean it over gradually, so a tap is a small correction and holding
// one pulls all the way. The mouse pushes it like a real one, and it comes back to the middle slowly.
class FlightStick
{
	public:
		void Reset() { *this = FlightStick(); }
		void AddMouse(double dx, double dy) { mouse_x += dx; mouse_y += dy; }
		// Returns true if the stick moved. +y is back, towards the player: nose up.
		// walk_scale is how far keys lean it while the "walk" key is held.
		bool Update(double dt_ms, const std::array<bool, ActionCount> &held, double mouse_gain, double walk_scale);
		void Output(PadOutput *out, double deadzone) const;
		double X() const { return x; }
		double Y() const { return y; }

	private:
		double keys_x = 0.0, keys_y = 0.0, pushed_x = 0.0, pushed_y = 0.0, mouse_x = 0.0, mouse_y = 0.0;
		double x = 0.0, y = 0.0;
};

// Tells a car from walking by the resistance GTA 6 puts on the R2 trigger: 0x21 is the gas pedal,
// 0x25 a gun. A plane has none, just like empty hands, so it can't be told apart this way.
class VehicleGuess
{
	public:
		// The set to change to, or the current one. Call it all the time.
		KeySet Update(double now_ms, int right_trigger, KeySet current);
		// The player changed the keys or got out: believe them until the pedal is gone
		void PlayerChose() { chosen = true; mine = false; }
		// The clock starts again from 0
		void ClockRestarted() { pedal_since = away_since = -1.0; }

	private:
		static constexpr int gas_pedal = 0x21, gun = 0x25;
		double pedal_since = -1.0, away_since = -1.0;
		bool chosen = false, mine = false;
};

PadOutput ComputePad(const std::array<bool, ActionCount> &held, double walk_scale);

} // namespace kbm

#endif // CHIAKI_KBMPROFILE_H

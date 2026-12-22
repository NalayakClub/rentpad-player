// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL

#include <kbmprofile.h>

#include <chiaki/controller.h>

#include <algorithm>
#include <cctype>
#include <cmath>
#include <sstream>

namespace kbm
{

namespace
{

struct ActionInfo
{
	Action action;
	const char *name;
};

const ActionInfo action_infos[] = {
	{ Action::Cross, "cross" },
	{ Action::Circle, "circle" },
	{ Action::Square, "square" },
	{ Action::Triangle, "triangle" },
	{ Action::L1, "l1" },
	{ Action::R1, "r1" },
	{ Action::L2, "l2" },
	{ Action::R2, "r2" },
	{ Action::L3, "l3" },
	{ Action::R3, "r3" },
	{ Action::Options, "options" },
	{ Action::Create, "create" },
	{ Action::Touchpad, "touchpad" },
	{ Action::PS, "ps" },
	{ Action::DpadUp, "dpad_up" },
	{ Action::DpadDown, "dpad_down" },
	{ Action::DpadLeft, "dpad_left" },
	{ Action::DpadRight, "dpad_right" },
	{ Action::LsUp, "ls_up" },
	{ Action::LsDown, "ls_down" },
	{ Action::LsLeft, "ls_left" },
	{ Action::LsRight, "ls_right" },
	{ Action::RsUp, "rs_up" },
	{ Action::RsDown, "rs_down" },
	{ Action::RsLeft, "rs_left" },
	{ Action::RsRight, "rs_right" },
	{ Action::Walk, "walk" },
	{ Action::Focus, "focus" },
	{ Action::TwoSticks, "two_sticks" },
	{ Action::DrivingKeys, "driving_keys" },
	{ Action::FlyingKeys, "flying_keys" },
};

static_assert(sizeof(action_infos) / sizeof(action_infos[0]) == ActionCount, "every action needs a name");

std::string Trim(const std::string &s)
{
	size_t b = 0, e = s.size();
	while(b < e && std::isspace(static_cast<unsigned char>(s[b])))
		b++;
	while(e > b && std::isspace(static_cast<unsigned char>(s[e - 1])))
		e--;
	return s.substr(b, e - b);
}

std::string Lower(std::string s)
{
	std::transform(s.begin(), s.end(), s.begin(), [](unsigned char c) { return static_cast<char>(std::tolower(c)); });
	return s;
}

std::vector<std::string> SplitList(const std::string &s)
{
	std::vector<std::string> result;
	std::string item;
	std::istringstream stream(s);
	while(std::getline(stream, item, ','))
	{
		item = Trim(item);
		if(!item.empty())
			result.push_back(item);
	}
	return result;
}

// Strips an inline comment (" ;..." or " #...") from a value.
std::string StripInlineComment(const std::string &value)
{
	for(size_t i = 0; i < value.size(); i++)
	{
		if((value[i] == ';' || value[i] == '#') && (i == 0 || std::isspace(static_cast<unsigned char>(value[i - 1]))))
			return Trim(value.substr(0, i));
	}
	return Trim(value);
}

bool ParseDouble(const std::string &s, double *out)
{
	try
	{
		size_t pos = 0;
		double v = std::stod(s, &pos);
		if(pos != s.size() || !std::isfinite(v))
			return false;
		*out = v;
		return true;
	}
	catch(...)
	{
		return false;
	}
}

bool ParseBool(const std::string &s, bool *out)
{
	std::string l = Lower(s);
	if(l == "true" || l == "1" || l == "yes" || l == "on")
		*out = true;
	else if(l == "false" || l == "0" || l == "no" || l == "off")
		*out = false;
	else
		return false;
	return true;
}

int16_t ToAxis(double v)
{
	v = std::clamp(v, -1.0, 1.0);
	return static_cast<int16_t>(std::lround(v * 32767.0));
}

} // namespace

const char *KeySetSection(KeySet set)
{
	switch(set)
	{
		case KeySet::Driving: return "driving";
		case KeySet::Flying: return "flying";
		default: return "bindings";
	}
}

const char *ActionName(Action action)
{
	for(const auto &info : action_infos)
		if(info.action == action)
			return info.name;
	return "";
}

std::optional<Action> ParseActionName(const std::string &name)
{
	std::string l = Lower(Trim(name));
	for(const auto &info : action_infos)
		if(l == info.name)
			return info.action;
	return std::nullopt;
}

IniDocument IniDocument::Parse(const std::string &text)
{
	IniDocument doc;
	std::istringstream stream(text);
	std::string raw;
	std::string section;
	while(std::getline(stream, raw))
	{
		if(!raw.empty() && raw.back() == '\r')
			raw.pop_back();
		Line line;
		line.raw = raw;
		std::string t = Trim(raw);
		if(!t.empty() && t.front() == '[' && t.back() == ']')
			section = Lower(Trim(t.substr(1, t.size() - 2)));
		line.section = section;
		if(!t.empty() && t.front() != ';' && t.front() != '#' && t.front() != '[')
		{
			size_t eq = t.find('=');
			if(eq != std::string::npos)
			{
				line.key = Lower(Trim(t.substr(0, eq)));
				line.value = StripInlineComment(t.substr(eq + 1));
			}
		}
		doc.lines.push_back(line);
	}
	return doc;
}

std::optional<std::string> IniDocument::Get(const std::string &section, const std::string &key) const
{
	std::string s = Lower(section), k = Lower(key);
	for(const auto &line : lines)
		if(line.section == s && line.key == k)
			return line.value;
	return std::nullopt;
}

std::vector<std::pair<std::string, std::string>> IniDocument::Entries(const std::string &section) const
{
	std::vector<std::pair<std::string, std::string>> result;
	std::string s = Lower(section);
	for(const auto &line : lines)
		if(line.section == s && !line.key.empty())
			result.emplace_back(line.key, line.value);
	return result;
}

void IniDocument::Set(const std::string &section, const std::string &key, const std::string &value)
{
	std::string s = Lower(section), k = Lower(key);
	for(auto &line : lines)
	{
		if(line.section == s && line.key == k)
		{
			line.value = value;
			line.raw = key + " = " + value;
			return;
		}
	}

	Line line;
	line.section = s;
	line.key = k;
	line.value = value;
	line.raw = key + " = " + value;

	// insert after the last line of the existing section
	size_t insert_at = lines.size();
	bool found = false;
	for(size_t i = 0; i < lines.size(); i++)
	{
		if(lines[i].section == s)
		{
			found = true;
			if(!Trim(lines[i].raw).empty())
				insert_at = i + 1;
		}
	}
	if(!found)
	{
		Line header;
		header.raw = "[" + section + "]";
		header.section = s;
		lines.push_back(header);
		insert_at = lines.size();
	}
	lines.insert(lines.begin() + static_cast<std::ptrdiff_t>(insert_at), line);
}

std::string IniDocument::ToString() const
{
	std::string result;
	for(const auto &line : lines)
	{
		result += line.raw;
		result += '\n';
	}
	return result;
}

Profile ParseProfile(const std::string &text)
{
	Profile profile;
	IniDocument doc = IniDocument::Parse(text);

	auto read_double = [&](const char *key, double *out, double min, double max) {
		auto v = doc.Get("mouse", key);
		if(!v)
			return;
		double d;
		if(!ParseDouble(*v, &d))
		{
			profile.warnings.push_back(std::string("[mouse] ") + key + ": not a number: " + *v);
			return;
		}
		if(d < min || d > max)
		{
			profile.warnings.push_back(std::string("[mouse] ") + key + ": out of range, clamped: " + *v);
			d = std::clamp(d, min, max);
		}
		*out = d;
	};
	auto read_bool = [&](const char *section, const char *key, bool *out) {
		auto v = doc.Get(section, key);
		if(v && !ParseBool(*v, out))
			profile.warnings.push_back(std::string("[") + section + "] " + key + ": not a boolean: " + *v);
	};

	AimConfig &aim = profile.aim;
	read_double("look_speed", &aim.look_speed, 0.05, 20.0);
	read_double("aim_speed", &aim.aim_speed, 0.05, 5.0);
	read_double("smooth_ms", &aim.smooth_ms, 1.0, 200.0);
	read_double("deadzone", &aim.deadzone, 0.0, 0.9);
	read_double("curve", &aim.curve, 0.3, 4.0);
	read_double("max_output", &aim.max_output, 0.05, 1.0);
	read_double("y_scale", &aim.y_scale, 0.0, 10.0);
	read_double("walk_scale", &aim.walk_scale, 0.0, 1.0);
	read_double("update_interval_ms", &aim.update_interval_ms, 1.0, 50.0);
	read_bool("mouse", "invert_y", &aim.invert_y);
	read_bool("general", "click_to_capture", &profile.click_to_capture);
	read_bool("general", "triangle_leaves_vehicle", &profile.triangle_leaves_vehicle);
	read_bool("general", "auto_keys", &profile.auto_keys);
	read_bool("general", "fly_with_mouse", &profile.fly_with_mouse);

	for(size_t i = 0; i < KeySetCount; i++)
	{
		const char *section = KeySetSection(static_cast<KeySet>(i));
		for(const auto &[key, value] : doc.Entries(section))
		{
			auto action = ParseActionName(key);
			if(!action)
			{
				profile.warnings.push_back(std::string("[") + section + "] unknown action: " + key);
				continue;
			}
			for(const auto &input : SplitList(value))
				profile.sets[i].push_back({ input, *action });
		}
	}
	return profile;
}

Profile ParseProfile(const std::string &text, Layout layout)
{
	Profile profile = ParseProfile(text);
	const IniDocument doc = IniDocument::Parse(text);
	const Profile defaults = ParseProfile(DefaultProfileText(layout));
	if(!doc.Get("general", "auto_keys"))
		profile.auto_keys = defaults.auto_keys;
	for(size_t i = 0; i < KeySetCount; i++)
	{
		const char *section = KeySetSection(static_cast<KeySet>(i));
		const std::vector<Binding> own = profile.sets[i];
		for(const auto &binding : defaults.sets[i])
		{
			// "cross =" with nothing after it was cleared on purpose
			if(doc.Get(section, ActionName(binding.action)))
				continue;
			const bool taken = std::any_of(own.begin(), own.end(), [&](const Binding &b) { return Lower(b.input) == Lower(binding.input); });
			if(!taken)
				profile.sets[i].push_back(binding);
		}
	}
	return profile;
}

void AimMapper::Update(double now_ms, bool aiming, int16_t *out_x, int16_t *out_y)
{
	const double passed = last_ms < 0.0 ? config.update_interval_ms : std::clamp(now_ms - last_ms, 0.1, 50.0);
	last_ms = now_ms;

	new_y *= config.y_scale * (config.invert_y ? -1.0 : 1.0);
	// Turning back: stop right away instead of finishing the old turn first
	if(new_x * behind_x + new_y * behind_y < 0.0)
		behind_x = behind_y = 0.0;
	behind_x += new_x;
	behind_y += new_y;
	new_x = new_y = 0.0;

	*out_x = *out_y = 0;
	double behind = std::hypot(behind_x, behind_y);
	if(behind < 1e-9)
		return;
	const double fastest = full_speed / (config.look_speed * (aiming ? config.aim_speed : 1.0));
	if(behind > fastest * max_behind_ms)
	{
		const double keep = fastest * max_behind_ms / behind;
		behind_x *= keep;
		behind_y *= keep;
		behind *= keep;
	}

	// The last bit is turned at a small steady speed, or it would take forever
	double speed = std::clamp(behind / config.smooth_ms, fastest * 0.03, fastest);
	speed = std::min(speed, behind / passed);
	const double magnitude = config.deadzone
			+ std::max(0.0, config.max_output - config.deadzone) * std::pow(speed / fastest, 1.0 / config.curve);
	*out_x = ToAxis(behind_x / behind * magnitude);
	*out_y = ToAxis(behind_y / behind * magnitude);

	const double left = std::max(0.0, 1.0 - speed * passed / behind);
	behind_x = left < 1e-6 ? 0.0 : behind_x * left;
	behind_y = left < 1e-6 ? 0.0 : behind_y * left;
}

bool StickPair::Update(double dt_ms, const std::array<bool, ActionCount> &held, double mouse_gain)
{
	static constexpr double speed = 2.5 / 1000.0; // from the middle to the edge in 0.4 s
	const auto push = [&held](Action plus, Action minus) {
		return (held[static_cast<size_t>(plus)] ? 1.0 : 0.0) - (held[static_cast<size_t>(minus)] ? 1.0 : 0.0);
	};
	const auto move = [](double *x, double *y, double dx, double dy) {
		const double old_x = *x, old_y = *y;
		*x += dx;
		*y += dy;
		const double length = std::hypot(*x, *y);
		if(length > 1.0)
		{
			*x /= length;
			*y /= length;
		}
		return std::fabs(*x - old_x) + std::fabs(*y - old_y) > 1e-6;
	};
	const double step = std::clamp(dt_ms, 0.0, 50.0) * speed;
	const bool left = move(&left_x, &left_y,
			push(Action::LsRight, Action::LsLeft) * step, push(Action::LsDown, Action::LsUp) * step);
	const bool right = move(&right_x, &right_y,
			push(Action::RsRight, Action::RsLeft) * step + mouse_x * mouse_gain,
			push(Action::RsDown, Action::RsUp) * step + mouse_y * mouse_gain);
	mouse_x = mouse_y = 0.0;
	return left || right;
}

void StickPair::Output(PadOutput *out) const
{
	out->left_x = ToAxis(left_x);
	out->left_y = ToAxis(left_y);
	out->right_x = ToAxis(right_x);
	out->right_y = ToAxis(right_y);
}

bool FlightStick::Update(double dt_ms, const std::array<bool, ActionCount> &held, double mouse_gain, double walk_scale)
{
	static constexpr double to_edge_ms = 400.0, to_middle_ms = 150.0, mouse_return_ms = 900.0;
	const double dt = std::clamp(dt_ms, 0.0, 50.0);
	const auto lean = [&](double *at, Action plus, Action minus) {
		const double reach = held[static_cast<size_t>(Action::Walk)] ? walk_scale : 1.0;
		const double to = (held[static_cast<size_t>(plus)] ? reach : 0.0) - (held[static_cast<size_t>(minus)] ? reach : 0.0);
		// Letting go, or changing direction, is quicker than leaning over
		const double step = dt / (to == 0.0 || to * *at < 0.0 ? to_middle_ms : to_edge_ms);
		*at = *at < to ? std::min(to, *at + step) : std::max(to, *at - step);
	};
	lean(&keys_x, Action::LsRight, Action::LsLeft);
	lean(&keys_y, Action::LsDown, Action::LsUp);

	const double back = std::exp(-dt / mouse_return_ms);
	pushed_x = pushed_x * back + mouse_x * mouse_gain;
	pushed_y = pushed_y * back + mouse_y * mouse_gain;
	mouse_x = mouse_y = 0.0;
	if(const double length = std::hypot(pushed_x, pushed_y); length > 1.0)
	{
		pushed_x /= length;
		pushed_y /= length;
	}

	double new_x = keys_x + pushed_x, new_y = keys_y + pushed_y;
	const double length = std::hypot(new_x, new_y);
	if(length > 1.0)
	{
		new_x /= length;
		new_y /= length;
	}
	else if(length < 0.02)
		new_x = new_y = 0.0;
	const bool moved = std::fabs(new_x - x) + std::fabs(new_y - y) > 1e-4;
	x = new_x;
	y = new_y;
	return moved;
}

void FlightStick::Output(PadOutput *out, double deadzone) const
{
	const double length = std::hypot(x, y);
	const double scale = length > 0.0 ? (deadzone + (1.0 - deadzone) * length) / length : 0.0;
	out->left_x = ToAxis(x * scale);
	out->left_y = ToAxis(y * scale);
}

KeySet VehicleGuess::Update(double now_ms, int right_trigger, KeySet current)
{
	if(right_trigger == gas_pedal)
	{
		away_since = -1.0;
		if(pedal_since < 0.0)
			pedal_since = now_ms;
		// Getting ready to throw a punch looks the same for a moment
		if(current == KeySet::Walking && !chosen && now_ms - pedal_since >= 1000.0)
		{
			mine = true;
			return KeySet::Driving;
		}
		return current;
	}
	pedal_since = -1.0;
	if(away_since < 0.0)
		away_since = now_ms;
	const double away = now_ms - away_since;
	// Changing gear lets go of the pedal for up to 0.7 s
	if(away >= 1500.0)
		chosen = false;
	if(current == KeySet::Driving && mine && away >= (right_trigger == gun ? 400.0 : 1500.0))
	{
		mine = false;
		return KeySet::Walking;
	}
	return current;
}

PadOutput ComputePad(const std::array<bool, ActionCount> &held, double walk_scale)
{
	auto h = [&](Action a) { return held[static_cast<size_t>(a)]; };
	PadOutput out;

	struct { Action action; uint32_t bit; } buttons[] = {
		{ Action::Cross, CHIAKI_CONTROLLER_BUTTON_CROSS },
		{ Action::Circle, CHIAKI_CONTROLLER_BUTTON_MOON },
		{ Action::Square, CHIAKI_CONTROLLER_BUTTON_BOX },
		{ Action::Triangle, CHIAKI_CONTROLLER_BUTTON_PYRAMID },
		{ Action::L1, CHIAKI_CONTROLLER_BUTTON_L1 },
		{ Action::R1, CHIAKI_CONTROLLER_BUTTON_R1 },
		{ Action::L3, CHIAKI_CONTROLLER_BUTTON_L3 },
		{ Action::R3, CHIAKI_CONTROLLER_BUTTON_R3 },
		{ Action::Options, CHIAKI_CONTROLLER_BUTTON_OPTIONS },
		{ Action::Create, CHIAKI_CONTROLLER_BUTTON_SHARE },
		{ Action::Touchpad, CHIAKI_CONTROLLER_BUTTON_TOUCHPAD },
		{ Action::PS, CHIAKI_CONTROLLER_BUTTON_PS },
		{ Action::DpadUp, CHIAKI_CONTROLLER_BUTTON_DPAD_UP },
		{ Action::DpadDown, CHIAKI_CONTROLLER_BUTTON_DPAD_DOWN },
		{ Action::DpadLeft, CHIAKI_CONTROLLER_BUTTON_DPAD_LEFT },
		{ Action::DpadRight, CHIAKI_CONTROLLER_BUTTON_DPAD_RIGHT },
	};
	for(const auto &b : buttons)
		if(h(b.action))
			out.buttons |= b.bit;
	if(h(Action::Focus))
		out.buttons |= CHIAKI_CONTROLLER_BUTTON_L3 | CHIAKI_CONTROLLER_BUTTON_R3;

	out.l2 = h(Action::L2) ? 0xff : 0;
	out.r2 = h(Action::R2) ? 0xff : 0;

	// Opposite directions cancel out; diagonals are normalized to the unit circle.
	auto stick = [](bool up, bool down, bool left, bool right, double scale, int16_t *x, int16_t *y) {
		double fx = (right ? 1.0 : 0.0) - (left ? 1.0 : 0.0);
		double fy = (down ? 1.0 : 0.0) - (up ? 1.0 : 0.0);
		double len = std::hypot(fx, fy);
		if(len > 1.0)
		{
			fx /= len;
			fy /= len;
		}
		*x = ToAxis(fx * scale);
		*y = ToAxis(fy * scale);
	};
	stick(h(Action::LsUp), h(Action::LsDown), h(Action::LsLeft), h(Action::LsRight),
			h(Action::Walk) ? walk_scale : 1.0, &out.left_x, &out.left_y);
	stick(h(Action::RsUp), h(Action::RsDown), h(Action::RsLeft), h(Action::RsRight),
			1.0, &out.right_x, &out.right_y);
	return out;
}

// The first flying keys had nose up on the arrows only, where nobody found it
static bool HasOldFlyingKeys(const IniDocument &doc)
{
	return doc.Get("flying", "ls_down") == "Down, 5" && doc.Get("flying", "ls_up") == "Up, 8"
			&& doc.Get("flying", "r1") == "MouseLeft, Space";
}

bool NeedsUpgrade(const std::string &text)
{
	const IniDocument doc = IniDocument::Parse(text);
	return doc.Get("mouse", "sensitivity").has_value() || HasOldFlyingKeys(doc);
}

std::string UpgradeProfile(const std::string &text, Layout layout)
{
	const IniDocument old = IniDocument::Parse(text);
	IniDocument doc = IniDocument::Parse(DefaultProfileText(layout));
	if(old.Get("mouse", "sensitivity"))
	{
		for(const char *key : { "invert_y", "y_scale", "walk_scale" })
			if(const auto value = old.Get("mouse", key))
				doc.Set("mouse", key, *value);
	}
	else
	{
		for(const auto &[key, value] : old.Entries("mouse"))
			doc.Set("mouse", key, value);
	}
	for(const auto &[key, value] : old.Entries("general"))
		doc.Set("general", key, value);
	const Profile profile = ParseProfile(text, layout);
	for(size_t set = 0; set < KeySetCount; set++)
	{
		if(profile.sets[set].empty())
			continue;
		for(const auto &info : action_infos)
		{
			std::string inputs;
			for(const auto &binding : profile.sets[set])
				if(binding.action == info.action)
					inputs += (inputs.empty() ? "" : ", ") + binding.input;
			const char *section = KeySetSection(static_cast<KeySet>(set));
			if(!inputs.empty() || doc.Get(section, info.name))
				doc.Set(section, info.name, inputs);
		}
	}
	if(HasOldFlyingKeys(doc))
	{
		const auto &keys = profile.Keys(KeySet::Flying);
		const bool ctrl_free = std::none_of(keys.begin(), keys.end(), [](const Binding &b) { return b.input == "Ctrl"; });
		doc.Set("flying", "ls_down", "Space, Down, 5");
		doc.Set("flying", "ls_up", ctrl_free ? "Ctrl, Up, 8" : "Up, 8");
		doc.Set("flying", "r1", "MouseLeft");
	}
	return doc.ToString();
}

const char *DefaultProfileText(Layout layout)
{
	static const char standard[] = R"INI(; RentPad Player keyboard and mouse controls.
; Easiest way to change them: Controls in RentPad Player.
; Changes made here apply the next time you click into the game.
;
; F2 shows the keys while you play. F8 lets go of the mouse. F9 and F10 make it slower or faster.

[general]
click_to_capture = true
; In a vehicle, the Triangle key also changes back to the walking keys.
triangle_leaves_vehicle = false

[mouse]
; How fast the camera turns. The main setting: 2 is twice as fast.
look_speed = 1
; Compared with look_speed, while aiming with L2.
aim_speed = 0.7
; Milliseconds the camera takes to catch up. Higher is smoother, lower is quicker.
smooth_ms = 20
; Raise it if small moves do nothing, lower it if they jump.
deadzone = 0.12
; 1 if the game's own stick response is set to Linear. Higher makes small moves quicker.
curve = 1.25
max_output = 1.0
y_scale = 1.0
invert_y = false
; How far the left stick moves while "walk" is held.
walk_scale = 0.45
update_interval_ms = 4

; button = key[, key ...]
; Keys:  A to Z, 0 to 9, F3 to F7, F12, Space, Tab, Enter, Esc, Backspace, Shift, Ctrl, Alt,
;        CapsLock, Up, Down, Left, Right, Insert, Delete, Home, End, PageUp, PageDown
; Mouse: MouseLeft, MouseRight, MouseMiddle, MouseBack, MouseForward, WheelUp, WheelDown
; focus is L3 and R3 together. two_sticks holds both sticks where you put them.
; driving_keys and flying_keys change to the sets further down, and back.

[bindings]
ls_up = W
ls_down = S
ls_left = A
ls_right = D
l3 = Shift
walk = CapsLock

r2 = MouseLeft
l2 = MouseRight
r3 = MouseMiddle
r1 = E
l1 = Q
focus = V

cross = Space
circle = C
square = R
triangle = F

dpad_up = Up, 1
dpad_right = Right, 2
dpad_down = Down, 3
dpad_left = Left, 4

touchpad = Tab
options = Esc
create = M
ps = Home

two_sticks = X
driving_keys = T

rs_up = I
rs_down = K
rs_left = J
rs_right = L

[driving]
r2 = W
l2 = S
ls_left = A
ls_right = D
ls_up = Up
ls_down = Down
l3 = Shift
walk = CapsLock

r3 = MouseMiddle
r1 = E, MouseLeft
l1 = Q, MouseRight
focus = V

cross = Space
circle = C
square = R
triangle = F

dpad_up = 1
dpad_right = Right, 2
dpad_down = 3
dpad_left = Left, 4

touchpad = Tab
options = Esc
create = M
ps = Home

two_sticks = X
driving_keys = T

rs_up = I
rs_down = K
rs_left = J
rs_right = L
)INI";
	// After GTA 5's own PC keys, matched to what each button does in GTA 6 on the PS5
	static const char gta[] = R"INI(; RentPad Player keyboard and mouse controls for GTA.
; Easiest way to change them: Controls in RentPad Player.
; Changes made here apply the next time you click into the game.
;
; F2 shows the keys while you play. F8 lets go of the mouse. F9 and F10 make it slower or faster.

[general]
click_to_capture = true
; In a vehicle, the Triangle key also changes back to the walking keys.
triangle_leaves_vehicle = true
; Changes to the driving keys by itself in a car.
auto_keys = true
; With the flying keys, the mouse is the plane's stick: pull it back to climb.
fly_with_mouse = true

[mouse]
; How fast the camera turns. The main setting: 2 is twice as fast.
look_speed = 1
; Compared with look_speed, while aiming with L2.
aim_speed = 0.7
; Milliseconds the camera takes to catch up. Higher is smoother, lower is quicker.
smooth_ms = 20
; Raise it if small moves do nothing, lower it if they jump.
deadzone = 0.12
; 1 if the game's own stick response is set to Linear. Higher makes small moves quicker.
curve = 1.25
max_output = 1.0
y_scale = 1.0
invert_y = false
; How far the left stick moves while "walk" is held.
walk_scale = 0.45
update_interval_ms = 4

; button = key[, key ...]
; Keys:  A to Z, 0 to 9, F3 to F7, F12, Space, Tab, Enter, Esc, Backspace, Shift, Ctrl, Alt,
;        CapsLock, Up, Down, Left, Right, Insert, Delete, Home, End, PageUp, PageDown
; Mouse: MouseLeft, MouseRight, MouseMiddle, MouseBack, MouseForward, WheelUp, WheelDown
; focus is L3 and R3 together. two_sticks holds both sticks where you put them.
; driving_keys and flying_keys change to the sets further down, and back.

[bindings]
ls_up = W
ls_down = S
ls_left = A
ls_right = D
l3 = Shift
walk = V

r2 = MouseLeft
l2 = MouseRight
r1 = Q
l1 = Tab
r3 = C, MouseMiddle

cross = Space
circle = Ctrl
square = R
triangle = F, E

dpad_up = Up, 1
dpad_right = Right, G, 2
dpad_down = Down, Z, 3
dpad_left = Left, 4

options = Esc, P
touchpad = M
create = N
ps = Home

focus = CapsLock
two_sticks = X
driving_keys = T
flying_keys = Y

rs_up = I
rs_down = K
rs_left = J
rs_right = L

[driving]
r2 = W
l2 = S
ls_left = A
ls_right = D
ls_up = Shift
ls_down = Ctrl
walk = V

cross = Space
triangle = F
l3 = E
circle = H
square = R

r1 = MouseLeft
l1 = Tab, MouseRight
r3 = C, MouseMiddle

dpad_up = Up, 1
dpad_right = Right, G, 2
dpad_down = Down, Z, 3
dpad_left = Left, Q, 4

options = Esc, P
touchpad = M
create = N
ps = Home

focus = CapsLock
two_sticks = X
driving_keys = T
flying_keys = Y

rs_up = I
rs_down = K
rs_left = J
rs_right = L

[flying]
r2 = W
l2 = S
square = A
circle = D
ls_up = Ctrl, Up, 8
ls_down = Space, Down, 5
ls_left = Left, 4
ls_right = Right, 6
walk = V

cross = Enter
triangle = F
l3 = G

r1 = MouseLeft
l1 = Tab, MouseRight
r3 = C, MouseMiddle

dpad_up = 1
dpad_right = 2
dpad_down = Z, 3
dpad_left = Q

options = Esc, P
touchpad = M
create = N
ps = Home

focus = CapsLock
two_sticks = X
driving_keys = T
flying_keys = Y

rs_up = I
rs_down = K
rs_left = J
rs_right = L
)INI";
	return layout == Layout::Gta ? gta : standard;
}

} // namespace kbm

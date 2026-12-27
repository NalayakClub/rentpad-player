// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL

// RentPad Player additions: the rentpad:// booking link, the session clock,
// the PlayStation sign-in helper and the editable keyboard + mouse controls.

#ifndef RENTPAD_H
#define RENTPAD_H

#include <pccheck.h>
#include <prompthints.h>

#include <QList>
#include <QObject>
#include <QPointer>
#include <QString>
#include <QTimer>
#include <QUrl>
#include <QVariantList>
#include <QVariantMap>

#include <functional>

class QJsonObject;
class QLocalServer;
class QNetworkAccessManager;
#ifdef RENTPAD_HAVE_WEBVIEW2
#include <signinwindow.h>
#endif

namespace rentpad
{

struct Booking
{
	QString id;
	QString game;
	QString host;
	qint64 start_ms = 0;
	qint64 end_ms = 0;
	qint64 server_now_ms = 0; // RentPad's clock when the link was made, 0 if missing
	QString key; // lets us tell RentPad about this one booking: connected, stopped. Empty if missing
	QString ps5; // which PS5, when the booking came from the player's RentPad account
	bool from_account = false;
	bool auto_start = true;
};

// Accepts only rentpad://play links with sane values. Anything else returns false.
bool ParseLink(const QString &link, Booking *out);

// rentpad://connect, the answer to our own "Connect RentPad": a one-time code and the check we sent along
bool ParseConnectLink(const QString &link, QString *code, QString *state);

// Hands the link to a RentPad Player that is already open. Returns true if one took it.
bool SendToRunning(const QString &link);

// From the name alone: a separate graphics card, or the graphics built into the processor?
bool IsGraphicsCard(const QString &name);

} // namespace rentpad

class RentPad : public QObject
{
	Q_OBJECT
	Q_PROPERTY(bool hasBooking READ HasBooking NOTIFY bookingChanged)
	Q_PROPERTY(QString bookingId READ BookingId NOTIFY bookingChanged)
	Q_PROPERTY(QString game READ Game NOTIFY bookingChanged)
	Q_PROPERTY(QString host READ Host NOTIFY bookingChanged)
	Q_PROPERTY(QString timeRange READ TimeRange NOTIFY bookingChanged)
	Q_PROPERTY(QString phase READ Phase NOTIFY tick)
	Q_PROPERTY(int secondsToStart READ SecondsToStart NOTIFY tick)
	Q_PROPERTY(int secondsLeft READ SecondsLeft NOTIFY tick)
	Q_PROPERTY(double progress READ Progress NOTIFY tick)
	// Play was pressed on rentpad.in: the game starts by itself once it can
	Q_PROPERTY(bool startPending READ StartPending WRITE SetStartPending NOTIFY startPendingChanged)
	// Connecting or playing: a link opened now must not end this session's clock
	Q_PROPERTY(bool inGame READ InGame WRITE SetInGame NOTIFY inGameChanged)
	// The PS5 the last booking was played on. Playing on it again takes a new booking
	Q_PROPERTY(QString bookedPs5 READ BookedPs5 NOTIFY bookedPs5Changed)
	Q_PROPERTY(QString bookedHost READ BookedHost NOTIFY bookedPs5Changed)
	// Every PS5 a booking was played on, and whose it was. PlayStation can go on listing one after its host
	// removed the player, so the first screen leaves out other hosts'
	Q_PROPERTY(QVariantMap playedPs5s READ PlayedPs5s NOTIFY bookedPs5Changed)
	// PS5s the player put away by hand
	Q_PROPERTY(QStringList hiddenPs5s READ HiddenPs5s NOTIFY hiddenPs5sChanged)
	// RentPad has noted that this session is over
	Q_PROPERTY(bool leftSaved READ LeftSaved NOTIFY leftSavedChanged)
	// The RentPad account, for the player's bookings. No password: rentpad.in asks in the browser
	Q_PROPERTY(bool linked READ Linked NOTIFY accountChanged)
	Q_PROPERTY(bool linking READ Linking NOTIFY accountChanged) // waiting for the browser
	Q_PROPERTY(QString accountName READ AccountName NOTIFY accountChanged)
	Q_PROPERTY(QString accountProblem READ AccountProblem NOTIFY accountChanged)
	// Paid sessions still to play, soonest first: id, game, host, day, time, live, current
	Q_PROPERTY(QVariantList bookings READ Bookings NOTIFY bookingsChanged)
	Q_PROPERTY(bool waitingForSignIn READ WaitingForSignIn NOTIFY waitingForSignInChanged)
	// Every button in every key set: set (0 walking, 1 driving, 2 flying), action, label, pad, group, inputs
	Q_PROPERTY(QVariantList keys READ Keys NOTIFY keysChanged)
	Q_PROPERTY(bool gtaKeys READ GtaKeys WRITE SetGtaKeys NOTIFY keysChanged)
	Q_PROPERTY(double lookSpeed READ LookSpeed WRITE SetLookSpeed NOTIFY keysChanged)
	Q_PROPERTY(double aimSpeed READ AimSpeed WRITE SetAimSpeed NOTIFY keysChanged)
	Q_PROPERTY(bool invertY READ InvertY WRITE SetInvertY NOTIFY keysChanged)
	Q_PROPERTY(bool mouseLook READ MouseLook WRITE SetMouseLook NOTIFY keysChanged)
	Q_PROPERTY(bool autoKeys READ AutoKeys WRITE SetAutoKeys NOTIFY keysChanged)
	Q_PROPERTY(bool flyWithMouse READ FlyWithMouse WRITE SetFlyWithMouse NOTIFY keysChanged)
	Q_PROPERTY(bool reduceMotion READ ReduceMotion WRITE SetReduceMotion NOTIFY reduceMotionChanged)
	// No separate graphics card, or this PC turned out slow: animations start switched off
	Q_PROPERTY(bool lightPc READ LightPc NOTIFY reduceMotionChanged)
	// Nobody clicked or typed for a few seconds, or another window is in front
	Q_PROPERTY(bool resting READ Resting NOTIFY restingChanged)
	Q_PROPERTY(QString version READ Version CONSTANT)
	Q_PROPERTY(PcCheck *check READ Check CONSTANT)
	Q_PROPERTY(PromptHints *hints READ Hints CONSTANT)

public:
	explicit RentPad(QObject *parent = nullptr);

	// The one instance the window, the engine and main() share.
	static RentPad *Instance();
	void ListenForLinks();

	bool HasBooking() const { return !booking.id.isEmpty(); }
	QString BookingId() const { return booking.id; }
	QString Game() const { return booking.game; }
	QString Host() const { return booking.host; }
	QString TimeRange() const;
	QString Phase() const;
	int SecondsToStart() const;
	int SecondsLeft() const;
	double Progress() const;
	bool WaitingForSignIn() const { return clipboard_timer.isActive(); }
	bool StartPending() const { return start_pending; }
	void SetStartPending(bool value);
	bool InGame() const { return in_game; }
	void SetInGame(bool value);
	QString BookedPs5() const { return booked_ps5; }
	QString BookedHost() const { return booked_host; }
	QVariantMap PlayedPs5s() const { return played_ps5s; }
	QStringList HiddenPs5s() const { return hidden_ps5s; }
	bool LeftSaved() const { return left_saved; }
	bool Linked() const { return !app_token.isEmpty(); }
	bool Linking() const { return !link_secret.isEmpty(); }
	QString AccountName() const { return app_name; }
	QString AccountProblem() const { return app_problem; }
	QVariantList Bookings() const;

	QVariantList Keys() const;
	bool GtaKeys() const;
	void SetGtaKeys(bool value);
	double LookSpeed() const;
	void SetLookSpeed(double value);
	double AimSpeed() const;
	void SetAimSpeed(double value);
	bool InvertY() const;
	void SetInvertY(bool value);
	// Off: clicking the game doesn't take the mouse, so the pointer stays on screen
	bool MouseLook() const;
	void SetMouseLook(bool value);
	bool AutoKeys() const;
	void SetAutoKeys(bool value);
	bool FlyWithMouse() const;
	void SetFlyWithMouse(bool value);
	bool ReduceMotion() const;
	void SetReduceMotion(bool value);
	bool LightPc() const;
	void SetGraphicsCard(bool value);
	// The menus couldn't be drawn in time on this PC. Remembered.
	void SetSlowMenus();
	bool Resting() const { return resting; }
	void SetResting(bool value);
	QString Version() const;
	PcCheck *Check() { return &pc_check; }
	PromptHints *Hints() { return &prompt_hints; }

	Q_INVOKABLE bool openLink(const QString &link);
	Q_INVOKABLE void clearBooking();
	Q_INVOKABLE void connectAccount();
	Q_INVOKABLE void disconnectAccount();
	Q_INVOKABLE void refreshBookings();
	// Puts one of the account's bookings on the first screen. Again: puts it back
	Q_INVOKABLE void openBooking(const QString &id);
	// Closes this copy and opens a new one that carries on with the same booking
	Q_INVOKABLE void restartApp();
	Q_INVOKABLE void openSessionRoom() const;
	// The game is on screen / the stream closed because the time is over
	Q_INVOKABLE void playingOn(const QString &ps5);
	Q_INVOKABLE void sessionOver();
	Q_INVOKABLE void hidePs5(const QString &ps5);
	Q_INVOKABLE void showHiddenPs5s();
	Q_INVOKABLE void openSite(const QString &path) const;

	// Shows Sony's sign-in page in our own window. False when this PC can't; the browser and
	// clipboard way below still works then.
	Q_INVOKABLE bool openSignIn(const QUrl &page);
	Q_INVOKABLE void closeSignIn();

	// Watches the clipboard for Sony's finished sign-in address, only while the
	// sign-in screen is waiting for it.
	Q_INVOKABLE void waitForSignIn();
	Q_INVOKABLE void stopWaitingForSignIn();
	Q_INVOKABLE QString clipboardText() const;

	// Returns an empty string, or why the key can't be used.
	Q_INVOKABLE QString bindKey(int set, const QString &action, int key);
	Q_INVOKABLE QString bindMouse(int set, const QString &action, int button);
	Q_INVOKABLE void resetKeys();
	// Reads the file again, after F9 and F10 changed it
	Q_INVOKABLE void refreshKeys() { emit keysChanged(); }

signals:
	void bookingChanged();
	void bookingOpened(); // by a link from rentpad.in, so bring it on screen
	void tick();
	void minutesLeft(int minutes); // 10, 5 and 1
	void timeUp();
	void startPendingChanged();
	void inGameChanged();
	void bookedPs5Changed();
	void hiddenPs5sChanged();
	void leftSavedChanged();
	void accountChanged();
	void bookingsChanged();
	void otherBookingIgnored(); // a link for another time or PS5 came in while playing
	void waitingForSignInChanged();
	void signInAddressFound(const QString &address);
	void signInDismissed();
	void signInFailed();
	void keysChanged();
	void reduceMotionChanged();
	void restingChanged();
	void linkReceived();

private:
	qint64 Now() const;
	void OnSecond();
	void CheckClipboard();
	void Take(const rentpad::Booking &next);
	void TakeNearest();
	void FinishConnecting(const QString &code);
	void ForgetAccount(const QString &problem);
	void ApplyBookings(const QJsonObject &answer);
	// done gets the HTTP status (0: no answer) and what came back
	void Post(const QString &path, const QJsonObject &body, const std::function<void(int, const QJsonObject &)> &done);
	void Report(const QString &id, const QString &key, const QString &step, int tries_left);
	QString Bind(int set, const QString &action, const QString &input);

	rentpad::Booking booking;
	qint64 clock_skew_ms = 0;
	int last_seconds_left = -1;
	bool start_pending = false;
	bool in_game = false;
	bool left_saved = false;
	QString booked_ps5;
	QString booked_host;
	QVariantMap played_ps5s;
	QStringList hidden_ps5s;
	QString joined_id; // the booking RentPad was told about
	QNetworkAccessManager *web = nullptr;
	QString app_token; // lists this player's paid bookings, nothing else
	QString app_name;
	QString app_problem;
	QString link_secret; // only while the browser is asking
	QString link_state;
	QList<rentpad::Booking> account_bookings;
	bool bookings_loading = false;
	qint64 bookings_at = 0;
	QTimer bookings_timer;
	bool graphics_card = true;
	bool slow_video = false;
	bool slow_menus = false;
	bool resting = false;
	PcCheck pc_check;
	PromptHints prompt_hints;
	QTimer second_timer;
	QTimer clipboard_timer;
	QLocalServer *server = nullptr;
#ifdef RENTPAD_HAVE_WEBVIEW2
	QPointer<SignInWindow> sign_in_window;
#endif
};

#endif // RENTPAD_H

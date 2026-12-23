// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL

// Finds out whether this PC and its network can play, before anyone's paid time depends on it.
// Graphics and video are tried in a hidden copy of the app (see pctest.h); the way that worked is
// kept. The result is advice: it never stops anyone from playing.

#ifndef RENTPAD_PCCHECK_H
#define RENTPAD_PCCHECK_H

#include <QElapsedTimer>
#include <QObject>
#include <QPointer>
#include <QProcess>
#include <QStringList>
#include <QTimer>
#include <QVariantMap>
#include <QVector>

class QNetworkAccessManager;
class QNetworkReply;
class QUdpSocket;
class Settings;

namespace rentpad
{

// What the hidden copy said before it closed or crashed
struct PcTestResult
{
	QString gpu;
	QString decoder;
	QString problem;
	double fps = 0;
	bool picture = false; // the first picture was drawn
	bool ended = false;
};
PcTestResult ParsePcTest(const QByteArray &output);

// Asks a STUN server how this PC looks from outside. Parse returns the outside port, or 0.
QByteArray StunRequest(const QByteArray &id);
quint16 ParseStunReply(const QByteArray &reply, QByteArray *id);

} // namespace rentpad

class PcCheck : public QObject
{
	Q_OBJECT
	Q_PROPERTY(bool running READ Running NOTIFY changed)
	Q_PROPERTY(bool finished READ Finished NOTIFY changed)
	Q_PROPERTY(bool due READ Due NOTIFY changed)
	Q_PROPERTY(bool needsRestart READ NeedsRestart NOTIFY changed)
	Q_PROPERTY(QString verdict READ Verdict NOTIFY changed)
	// Each has "status" (wait, run, good, warn or bad), "text" and "help"
	Q_PROPERTY(QVariantMap graphics READ Graphics NOTIFY changed)
	Q_PROPERTY(QVariantMap video READ Video NOTIFY changed)
	Q_PROPERTY(QVariantMap internet READ Internet NOTIFY changed)

public:
	explicit PcCheck(QObject *parent = nullptr);
	~PcCheck() override;

	// The settings to keep a better way of drawing or decoding in, and what the window uses now
	void Use(Settings *settings, bool running_vulkan);

	bool Running() const { return running; }
	bool Finished() const { return finished; }
	bool Due() const;
	bool NeedsRestart() const { return needs_restart; }
	QString Verdict() const; // of the last check: good, warn, bad, skipped or empty
	QVariantMap Graphics() const { return graphics; }
	QVariantMap Video() const { return video; }
	QVariantMap Internet() const { return internet; }

	Q_INVOKABLE void start();
	Q_INVOKABLE void cancel();
	Q_INVOKABLE void skip();
	// Something went wrong that this check should have caught, so ask for it again
	static void Forget();
	// The last check found this PC slower at video than a smooth game needs
	static bool SlowVideo();

signals:
	void changed();

private:
	struct Attempt { QString renderer; QString decoder; };

	void NextAttempt();
	void AttemptDone(bool crashed);
	void GraphicsDone();
	void StartNetwork();
	void SendProbe();
	void ReadProbes();
	void ProbesDone();
	void StartDownload();
	void DownloadDone();
	void Finish();
	void StopWork();

	Settings *settings = nullptr;
	bool running_vulkan = true;
	bool running = false;
	bool finished = false;
	bool needs_restart = false;
	QVariantMap graphics, video, internet;

	QPointer<QProcess> child;
	QTimer child_limit;
	QByteArray child_output;
	QVector<Attempt> attempts;
	Attempt current;
	QString configured_decoder;
	QString gpu;
	QString best_renderer, best_decoder;
	double best_fps = 0;
	QStringList drawing_renderers; // those that got the first picture up

	QUdpSocket *udp = nullptr;
	QTimer probe_timer;
	QElapsedTimer probe_clock;
	struct Probe { QByteArray id; qint64 sent; int server; double ms; };
	QVector<Probe> probes;
	struct Server { QString name; quint16 port; QString address; quint16 seen_port; };
	QVector<Server> servers;
	bool direct = true;      // other players and PS5s can reach this network
	bool answered = false;   // the network lets game traffic out at all
	double lost = 0;
	double jitter_ms = 0;

	QNetworkAccessManager *network = nullptr;
	QPointer<QNetworkReply> download;
	QTimer download_limit;
	QElapsedTimer download_clock;
	qint64 download_bytes = 0;
	double download_seconds = 0;
};

#endif

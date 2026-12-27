// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL
// Watches the game's picture for controller buttons and tells the game screen where they are.

#ifndef CHIAKI_PROMPTHINTS_H
#define CHIAKI_PROMPTHINTS_H

#include <promptreader.h>

#include <QElapsedTimer>
#include <QObject>
#include <QThreadPool>
#include <QVariantList>

#include <atomic>

struct AVFrame;

class PromptHints : public QObject
{
	Q_OBJECT
	// The player's choice, remembered
	Q_PROPERTY(bool wanted READ Wanted WRITE SetWanted NOTIFY wantedChanged)
	// The game screen turns this on while keys go to the game
	Q_PROPERTY(bool active READ Active WRITE SetActive NOTIFY activeChanged)
	// [{ button, x, y, size }], as parts of the picture's width, height and height. One that goes leaves
	// its place empty (button ""), so the others keep theirs and nothing has to be made again.
	Q_PROPERTY(QVariantList prompts READ Prompts NOTIFY promptsChanged)
	Q_PROPERTY(double pictureShape READ PictureShape NOTIFY promptsChanged) // width / height

public:
	explicit PromptHints(QObject *parent = nullptr);
	~PromptHints() override;

	bool Wanted() const;
	void SetWanted(bool value);
	bool Active() const { return active.load(); }
	void SetActive(bool value);
	QVariantList Prompts() const { return shown; }
	double PictureShape() const { return shape; }

	// Called for every picture once it has been drawn, from the thread that drew it. Until then the
	// renderer owns the picture and nobody else may touch it. Reads a few a second, elsewhere.
	void Offer(const AVFrame *drawn);
	// Before the graphics card's device goes away: returns when no picture is being read
	void Finish();

	// Copies the picture out of the graphics card if it has to, then reads it
	static bool ReadFrame(const AVFrame *frame, std::vector<prompts::Prompt> *found);

signals:
	void wantedChanged();
	void activeChanged();
	void promptsChanged();

private:
	void Show(const std::vector<prompts::Prompt> &found, int width, int height);
	void Clear();

	std::atomic<bool> active { false };
	std::atomic<bool> busy { false };
	std::atomic<int> failures { 0 };
	std::atomic<qint64> last_ms { 0 };
	std::atomic<int> gap_ms { 0 }; // the time from one read to the next
	std::atomic<int> least_gap_ms { 0 };
	std::atomic<int> same_reads { 0 }; // how many reads in a row found just what's shown
	QElapsedTimer clock;
	QThreadPool worker;
	QVariantList shown;
	QList<bool> missed; // for each one shown: not in the last picture
	double shape = 16.0 / 9.0;
};

#endif

// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL

// Shows Sony's own sign-in page in a small window (Windows' built-in WebView2) and closes itself
// when Sony sends the player on to its finishing address. Nothing on the page is read.

#ifndef RENTPAD_SIGNINWINDOW_H
#define RENTPAD_SIGNINWINDOW_H

#include <QString>
#include <QUrl>
#include <QWindow>

struct ICoreWebView2;
struct ICoreWebView2Controller;
struct ICoreWebView2Environment;

class SignInWindow : public QWindow
{
	Q_OBJECT

public:
	// finish_prefix: how the address starts that means signing in is done
	SignInWindow(const QUrl &first_page, const QString &finish_prefix, QWindow *owner);
	~SignInWindow() override;

	// False when this PC can't show it; use the normal browser then.
	bool Open();

signals:
	void finished(const QString &address);
	void dismissed(); // closed by the player
	void failed();    // couldn't show the page after all

protected:
	void resizeEvent(QResizeEvent *event) override;
	void moveEvent(QMoveEvent *event) override;
	void focusInEvent(QFocusEvent *event) override;
	void closeEvent(QCloseEvent *event) override;

private:
	void HaveEnvironment(ICoreWebView2Environment *environment);
	void HaveController(ICoreWebView2Controller *new_controller);
	bool AllowPage(const QString &address); // false: don't load it
	void ShowAddress();
	void FitPage();
	void Fail();

	const QUrl first_page;
	const QString finish_prefix;
	ICoreWebView2Controller *controller = nullptr;
	ICoreWebView2 *page = nullptr;
	bool done = false;
};

#endif // RENTPAD_SIGNINWINDOW_H

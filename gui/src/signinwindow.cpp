// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL

#include <signinwindow.h>

#include <QCloseEvent>
#include <QDir>
#include <QPointer>
#include <QScreen>
#include <QStandardPaths>

#include <atomic>
#include <functional>

#include <windows.h>
#include <objbase.h>
#include <WebView2.h>

namespace
{

// The smallest COM callback object WebView2 accepts.
template<typename Interface, const IID *interface_id, typename... Args>
class Callback final : public Interface
{
public:
	explicit Callback(std::function<void(Args...)> call) : call(std::move(call)) {}

	HRESULT STDMETHODCALLTYPE QueryInterface(REFIID id, void **out) override
	{
		if(!out)
			return E_POINTER;
		if(!IsEqualIID(id, IID_IUnknown) && !IsEqualIID(id, *interface_id))
		{
			*out = nullptr;
			return E_NOINTERFACE;
		}
		*out = static_cast<Interface *>(this);
		AddRef();
		return S_OK;
	}
	ULONG STDMETHODCALLTYPE AddRef() override { return ++references; }
	ULONG STDMETHODCALLTYPE Release() override
	{
		const ULONG left = --references;
		if(!left)
			delete this;
		return left;
	}
	HRESULT STDMETHODCALLTYPE Invoke(Args... args) override
	{
		call(args...);
		return S_OK;
	}

private:
	std::function<void(Args...)> call;
	std::atomic<ULONG> references{1};
};

using EnvironmentReady = Callback<ICoreWebView2CreateCoreWebView2EnvironmentCompletedHandler,
	&IID_ICoreWebView2CreateCoreWebView2EnvironmentCompletedHandler, HRESULT, ICoreWebView2Environment *>;
using ControllerReady = Callback<ICoreWebView2CreateCoreWebView2ControllerCompletedHandler,
	&IID_ICoreWebView2CreateCoreWebView2ControllerCompletedHandler, HRESULT, ICoreWebView2Controller *>;
using PageStarting = Callback<ICoreWebView2NavigationStartingEventHandler,
	&IID_ICoreWebView2NavigationStartingEventHandler, ICoreWebView2 *, ICoreWebView2NavigationStartingEventArgs *>;
using AddressChanged = Callback<ICoreWebView2SourceChangedEventHandler,
	&IID_ICoreWebView2SourceChangedEventHandler, ICoreWebView2 *, ICoreWebView2SourceChangedEventArgs *>;

const wchar_t *Wide(const QString &text)
{
	return reinterpret_cast<const wchar_t *>(text.utf16());
}

QString TakeText(LPWSTR text)
{
	const QString out = text ? QString::fromWCharArray(text) : QString();
	CoTaskMemFree(text);
	return out;
}

} // namespace

SignInWindow::SignInWindow(const QUrl &first_page, const QString &finish_prefix, QWindow *owner)
	: first_page(first_page), finish_prefix(finish_prefix)
{
	setFlags(Qt::Window | Qt::WindowTitleHint | Qt::WindowSystemMenuHint | Qt::WindowCloseButtonHint);
	setTitle(tr("Sign in to PlayStation"));
	setMinimumSize(QSize(380, 480));
	QSize size(520, 760);
	if(owner)
	{
		setTransientParent(owner);
		setScreen(owner->screen());
	}
	if(const QScreen *on = screen())
	{
		const QRect space = on->availableGeometry();
		size = size.boundedTo(space.size() - QSize(40, 80));
		QRect place(QPoint(), size);
		place.moveCenter(owner && !owner->geometry().isEmpty() ? owner->geometry().center() : space.center());
		place.moveLeft(qBound(space.left(), place.left(), space.right() - place.width()));
		place.moveTop(qBound(space.top() + 40, place.top(), qMax(space.top() + 40, space.bottom() - place.height())));
		setGeometry(place);
	}
	else
		resize(size);
}

SignInWindow::~SignInWindow()
{
	done = true;
	if(controller)
		controller->Close();
	if(page)
		page->Release();
	if(controller)
		controller->Release();
}

bool SignInWindow::Open()
{
	if(first_page.scheme() != QLatin1String("https"))
		return false;
	LPWSTR version = nullptr;
	const HRESULT found = GetAvailableCoreWebView2BrowserVersionString(nullptr, &version);
	if(FAILED(found) || TakeText(version).isEmpty())
		return false;

	const QString folder = QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation) + QStringLiteral("/sign-in");
	if(!QDir().mkpath(folder))
		return false;
	const QPointer<SignInWindow> self(this);
	auto *ready = new EnvironmentReady([self](HRESULT result, ICoreWebView2Environment *environment) {
		if(!self)
			return;
		if(FAILED(result) || !environment)
			self->Fail();
		else
			self->HaveEnvironment(environment);
	});
	const HRESULT started = CreateCoreWebView2EnvironmentWithOptions(nullptr, Wide(QDir::toNativeSeparators(folder)), nullptr, ready);
	ready->Release();
	if(FAILED(started))
		return false;
	show();
	requestActivate();
	return true;
}

void SignInWindow::HaveEnvironment(ICoreWebView2Environment *environment)
{
	if(done)
		return;
	const QPointer<SignInWindow> self(this);
	auto *ready = new ControllerReady([self](HRESULT result, ICoreWebView2Controller *new_controller) {
		if(!self)
		{
			if(new_controller)
				new_controller->Close();
			return;
		}
		if(FAILED(result) || !new_controller)
			self->Fail();
		else
			self->HaveController(new_controller);
	});

	// Private mode, so the account isn't left signed in on a shared PC. Without it, use the browser.
	HRESULT started = E_NOINTERFACE;
	ICoreWebView2Environment10 *with_options = nullptr;
	if(SUCCEEDED(environment->QueryInterface(IID_ICoreWebView2Environment10, reinterpret_cast<void **>(&with_options))) && with_options)
	{
		ICoreWebView2ControllerOptions *options = nullptr;
		started = with_options->CreateCoreWebView2ControllerOptions(&options);
		if(SUCCEEDED(started) && options)
		{
			started = options->put_IsInPrivateModeEnabled(TRUE);
			if(SUCCEEDED(started))
				started = with_options->CreateCoreWebView2ControllerWithOptions(reinterpret_cast<HWND>(winId()), options, ready);
			options->Release();
		}
		with_options->Release();
	}
	ready->Release();
	if(FAILED(started))
		Fail();
}

void SignInWindow::HaveController(ICoreWebView2Controller *new_controller)
{
	if(done)
	{
		new_controller->Close();
		return;
	}
	controller = new_controller;
	controller->AddRef();
	if(FAILED(controller->get_CoreWebView2(&page)) || !page)
	{
		page = nullptr;
		Fail();
		return;
	}

	ICoreWebView2Settings *settings = nullptr;
	if(SUCCEEDED(page->get_Settings(&settings)) && settings)
	{
		settings->put_AreDevToolsEnabled(FALSE);
		settings->put_IsStatusBarEnabled(FALSE);
		settings->put_AreHostObjectsAllowed(FALSE);
		settings->put_IsWebMessageEnabled(FALSE);
		settings->Release();
	}

	const QPointer<SignInWindow> self(this);
	EventRegistrationToken token = {};
	auto *starting = new PageStarting([self](ICoreWebView2 *, ICoreWebView2NavigationStartingEventArgs *args) {
		LPWSTR address = nullptr;
		if(self && args && SUCCEEDED(args->get_Uri(&address)) && !self->AllowPage(TakeText(address)))
			args->put_Cancel(TRUE);
	});
	const HRESULT watching = page->add_NavigationStarting(starting, &token);
	starting->Release();
	auto *changed = new AddressChanged([self](ICoreWebView2 *, ICoreWebView2SourceChangedEventArgs *) {
		if(self)
			self->ShowAddress();
	});
	page->add_SourceChanged(changed, &token);
	changed->Release();

	FitPage();
	controller->put_IsVisible(TRUE);
	const QString address = QString::fromLatin1(first_page.toEncoded());
	if(FAILED(watching) || FAILED(page->Navigate(Wide(address))))
	{
		Fail();
		return;
	}
	controller->MoveFocus(COREWEBVIEW2_MOVE_FOCUS_REASON_PROGRAMMATIC);
}

bool SignInWindow::AllowPage(const QString &address)
{
	if(address.startsWith(finish_prefix))
	{
		if(!done)
		{
			done = true;
			// Not from inside WebView2's own call: whoever listens will delete this window.
			QMetaObject::invokeMethod(this, [this, address]() { emit finished(address); }, Qt::QueuedConnection);
		}
		return false;
	}
	return address.startsWith(QLatin1String("https://"), Qt::CaseInsensitive) || address == QLatin1String("about:blank");
}

// The player should be able to see that this really is Sony's page.
void SignInWindow::ShowAddress()
{
	LPWSTR text = nullptr;
	if(!page || FAILED(page->get_Source(&text)))
		return;
	const QString host = QUrl(TakeText(text)).host();
	setTitle(host.isEmpty() ? tr("Sign in to PlayStation") : tr("Sign in to PlayStation") + QStringLiteral("  ·  https://") + host);
}

void SignInWindow::FitPage()
{
	RECT area;
	if(controller && GetClientRect(reinterpret_cast<HWND>(winId()), &area))
		controller->put_Bounds(area);
}

void SignInWindow::Fail()
{
	if(done)
		return;
	done = true;
	QMetaObject::invokeMethod(this, [this]() { emit failed(); }, Qt::QueuedConnection);
}

void SignInWindow::resizeEvent(QResizeEvent *event)
{
	QWindow::resizeEvent(event);
	FitPage();
}

void SignInWindow::moveEvent(QMoveEvent *event)
{
	QWindow::moveEvent(event);
	if(controller)
		controller->NotifyParentWindowPositionChanged();
}

void SignInWindow::focusInEvent(QFocusEvent *event)
{
	QWindow::focusInEvent(event);
	if(controller)
		controller->MoveFocus(COREWEBVIEW2_MOVE_FOCUS_REASON_PROGRAMMATIC);
}

void SignInWindow::closeEvent(QCloseEvent *event)
{
	QWindow::closeEvent(event);
	if(done)
		return;
	done = true;
	QMetaObject::invokeMethod(this, [this]() { emit dismissed(); }, Qt::QueuedConnection);
}

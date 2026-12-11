//! Music and films over a local HTTP server — for Linux.
//!
//! WebKitGTK's media player accepts only the URI schemes on its allow-list (blob, data, file, http,
//! https), so it refuses the app's `media://` scheme before GStreamer even starts
//! (docs/media-http-server.md). Forcing the scheme through only moves the failure into GStreamer,
//! which has no handler for a custom scheme. So on Linux the engine also serves the same files
//! (the same media::serve logic: token, ranges, CORS) over http://127.0.0.1 on a port the OS picks,
//! and the pages ask the engine (`media_origin`) which base URL to use.
//!
//! The server is a thin shell: every request (GET, HEAD, OPTIONS — the body is never read) is handed
//! to media::serve on a blocking thread and its answer is passed straight back. Windows and macOS
//! keep their custom schemes (WebView2 spells it http://media.localhost, WebKit media://localhost);
//! only `media_origin` exists there, and only on Linux does the server run.

#[cfg(target_os = "linux")]
use std::sync::atomic::{AtomicUsize, Ordering};

/// The base URL the pages build media URLs from (`media_origin`): the local HTTP server on Linux,
/// WebView2's spelling of the custom scheme on Windows, the scheme itself on macOS.
#[tauri::command]
pub fn media_origin() -> String {
    origin()
}

#[cfg(target_os = "linux")]
fn origin() -> String {
    let port = PORT.load(Ordering::Relaxed);
    if port == 0 { return String::new(); }
    format!("http://127.0.0.1:{port}")
}

#[cfg(windows)]
fn origin() -> String {
    String::from("http://media.localhost")
}

#[cfg(not(any(target_os = "linux", windows)))]
fn origin() -> String {
    String::from("media://localhost")
}

#[cfg(target_os = "linux")]
mod server {
    use std::sync::atomic::Ordering;

    use super::PORT;
    use axum::body::Body;
    use axum::extract::Request as AxumRequest;
    use axum::response::Response as AxumResponse;
    use axum::Router;
    use tauri::http::{Request as HttpRequest, Response as HttpResponse, StatusCode};

    /// One request. media::serve reads only the path and the headers (GET, HEAD and OPTIONS carry no
    /// body), so the axum body is dropped and an empty one is built for it; the answer's status,
    /// headers and bytes go back untouched. The file reads run on a blocking thread, as in the
    /// media:// scheme handler.
    async fn handle(req: AxumRequest) -> AxumResponse {
        let (parts, _body) = req.into_parts();
        let req = HttpRequest::from_parts(parts, Vec::new());
        let resp = match tauri::async_runtime::spawn_blocking(move || crate::media::serve(&req)).await {
            Ok(resp) => resp,
            Err(_) => {
                let mut resp = HttpResponse::new(Vec::new());
                *resp.status_mut() = StatusCode::INTERNAL_SERVER_ERROR;
                resp
            }
        };
        let (parts, body) = resp.into_parts();
        let mut res = AxumResponse::new(Body::from(body));
        *res.status_mut() = parts.status;
        *res.headers_mut() = parts.headers;
        res
    }

    /// Bind 127.0.0.1:0 — the OS picks a free port, so there is no fixed port to collide with —
    /// remember it for `media_origin`, and serve until the process ends. Called from the setup
    /// callback; a failure here is logged, not fatal (the pages then get no media, as before).
    /// Everything tokio-related happens inside the spawned task: setup runs outside the runtime
    /// context, and `from_std` and `axum::serve` both need one (`tauri::async_runtime` supplies it).
    pub fn start() -> std::io::Result<()> {
        let listener = std::net::TcpListener::bind("127.0.0.1:0")?;
        let port = listener.local_addr()?.port();
        PORT.store(usize::from(port), Ordering::Relaxed);
        tauri::async_runtime::spawn(async move {
            let Ok(tokio_listener) = tokio::net::TcpListener::from_std(listener) else {
                eprintln!("stellarvisor: the media server could not take the socket");
                return;
            };
            let app = Router::new().fallback(handle);
            if let Err(e) = axum::serve(tokio_listener, app).await {
                eprintln!("stellarvisor: the media server stopped: {e}");
            }
        });
        Ok(())
    }
}

#[cfg(target_os = "linux")]
pub use server::start;

#[cfg(target_os = "linux")]
static PORT: AtomicUsize = AtomicUsize::new(0);
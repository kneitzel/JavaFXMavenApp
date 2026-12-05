const container = document.getElementById("app");
const startup = document.getElementById("startup");
const status = document.getElementById("status");
const progress = document.getElementById("progress");
const elapsed = document.getElementById("elapsed");
const restart = document.getElementById("restart");

const bootStages = {
  compile: "Preparing the Linux kernel…",
  compiled: "Preparing the Linux guest…",
  start: "Booting the Linux guest…",
};

function showStartup(message, fraction) {
  if (status.textContent !== message) status.textContent = message;
  if (fraction === undefined) progress.removeAttribute("value");
  else progress.value = fraction;
}

function showBootProgress(event) {
  // The download and compilation can overlap. Only count bytes during the download.
  if (event.stage === "download") {
    const message = event.what === "kernel" ? "Downloading the Linux kernel…" : "Downloading the Linux boot files…";
    const fraction = event.total > 0 ? event.loaded / event.total : undefined;
    showStartup(message, fraction);
  } else if (bootStages[event.stage]) {
    showStartup(bootStages[event.stage]);
  }
}

function updateElapsed() {
  const seconds = Math.floor(performance.now() / 1000);
  const minutes = Math.floor(seconds / 60);
  elapsed.textContent = `Elapsed ${minutes}:${String(seconds % 60).padStart(2, "0")}`;
}

function viewportSize() {
  return `${Math.max(1, container.clientWidth)}x${Math.max(1, container.clientHeight)}`;
}

function followViewport(stdin, initialSize, onError) {
  const writer = stdin.getWriter();
  let sent = initialSize;
  let sending = false;
  let done = false;
  const observer = new ResizeObserver(async () => {
    if (sending || done) return;
    sending = true;
    try {
      let size = viewportSize();
      while (!done && size !== sent) {
        await writer.write(`${size}\n`);
        sent = size;
        size = viewportSize();
      }
    } catch (error) {
      if (!done) onError(error);
    } finally {
      sending = false;
    }
  });
  observer.observe(container);
  return () => {
    done = true;
    observer.disconnect();
    writer.releaseLock();
  };
}

function logOutput(stream, log) {
  stream.pipeThrough(new TextDecoderStream()).pipeTo(new WritableStream({
    write: text => log(text.trimEnd()),
  })).catch(error => console.debug("Guest output closed", error));
}

async function start() {
  let guest;
  let compositor;
  let stopResize;
  let firstFrameTimer;
  updateElapsed();
  const elapsedTimer = setInterval(updateElapsed, 1000);
  try {
    const [{ checkSupport, createKernel }, { createStreamLink, createWland }] = await Promise.all([
      import("./unkernel/web.mjs"),
      import("./wland/client.mjs"),
    ]);
    showStartup("Checking browser support…");
    const support = await checkSupport();
    if (!support.ok) throw new Error(support.problems.join(" "));

    showStartup("Loading the Linux kernel…");
    guest = await createKernel({
      distro: new URL("./app.erofs", import.meta.url),
      worker: true,
      memoryMiB: 1536,
      shm: true,
      onProgress: showBootProgress,
      signal: AbortSignal.timeout(180_000),
    });
    let primary;
    let stackingOrder = 0;
    const firstFrame = Promise.withResolvers();
    showStartup("Preparing the app display…");
    compositor = await createWland({
      container,
      link: createStreamLink(guest.vsock.listen(1023)),
      buffers: {
        open: handle => guest.shm.openId(handle.id),
        async read(file, offset, destination) {
          destination.set(await file.read(offset, destination.length));
        },
        close: file => void file.close(),
      },
      decorations: "server",
      shortcuts: { keys: false, drag: false },
      dnd: false,
      mount(window) {
        const { element } = window;
        primary ??= window.key;
        const isPrimary = window.key === primary;
        const left = isPrimary ? 0 : 32;
        const top = isPrimary ? 0 : 48;
        element.style.left = `${left}px`;
        element.style.top = `${top}px`;
        if (isPrimary) element.dataset.primaryStage = "";
        const raise = () => { element.style.zIndex = isPrimary ? "0" : String(++stackingOrder); };
        raise();
        element.addEventListener("pointerdown", raise, true);
        container.append(element);
        compositor.engine.setWindowPosition(window.conn, window.surface, left, top);
      },
      onEvent(event) {
        if (event.type === "open" && !startup.hidden) showStartup("Opening the JavaFX window…");
        if (event.type === "commit" && event.width > 0
            && `c${event.conn}s${event.surface}` === primary) {
          firstFrame.resolve();
        }
      },
    });

    showStartup("Starting Java and JavaFX…");
    const initialSize = viewportSize();
    const app = await guest.spawn("/opt/launch-javafx", [`--browser-viewport=${initialSize}`], {
      pty: false,
      user: "user",
    });
    logOutput(app.stdout, console.debug);
    logOutput(app.stderr, console.warn);
    const resizeError = Promise.withResolvers();
    stopResize = followViewport(app.stdin, initialSize, resizeError.reject);

    const finished = Promise.race([
      app.ended.then(result => result.type === "exit" && result.code === 0
        ? "JavaFX closed."
        : "JavaFX exited unexpectedly. Check the browser console for details."),
      guest.exited.then(() => "The Linux guest stopped."),
      resizeError.promise,
    ]);
    const firstFrameTimeout = new Promise((_, reject) => {
      firstFrameTimer = setTimeout(() => reject(new Error("JavaFX did not open a window in time.")), 180_000);
    });
    const firstResult = await Promise.race([firstFrame.promise, firstFrameTimeout, finished]);
    clearTimeout(firstFrameTimer);
    clearInterval(elapsedTimer);
    if (firstResult === undefined) {
      startup.hidden = true;
      status.textContent = await finished;
    } else {
      status.textContent = firstResult;
    }
  } catch (error) {
    console.error(error);
    status.textContent = `Unable to start or run JavaFX. ${error.message}`;
  } finally {
    clearInterval(elapsedTimer);
    clearTimeout(firstFrameTimer);
    stopResize?.();
    compositor?.dispose();
    guest?.stop();
    progress.hidden = true;
    elapsed.hidden = true;
    startup.hidden = false;
    restart.hidden = false;
  }
}

restart.addEventListener("click", () => location.reload());
void start();

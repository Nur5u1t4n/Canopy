import * as zebar from 'https://esm.sh/zebar@3.0';

const channel = new BroadcastChannel('canopy-tooltip');
const TOOLTIP_WIDGET = 'Canopy Tooltip';
const TOOLTIP_PRESET = 'Tooltip';
const SHOW_DELAY_MS = 420;
const HIDE_DELAY_MS = 90;
const EDGE_PADDING = 8;
const POINTER_OFFSET = 14;

let activeTarget = null;
let showTimeoutId = null;
let hideTimeoutId = null;
let startPromise = null;
let widgetStarted = false;
let requestSequence = 0;
let activeRequestId = null;

function clearShowTimeout() {
  if (showTimeoutId !== null) {
    clearTimeout(showTimeoutId);
    showTimeoutId = null;
  }
}

function clearHideTimeout() {
  if (hideTimeoutId !== null) {
    clearTimeout(hideTimeoutId);
    hideTimeoutId = null;
  }
}

function getTooltipTarget(node) {
  return node instanceof Element ? node.closest('[data-tooltip]') : null;
}

function getPointerPosition(target, pointerEvent) {
  const rect = target.getBoundingClientRect();
  return {
    pointerX: Number.isFinite(pointerEvent?.screenX)
      ? pointerEvent.screenX
      : window.screenX + rect.left + rect.width / 2,
    pointerY: Number.isFinite(pointerEvent?.screenY)
      ? pointerEvent.screenY
      : window.screenY + rect.bottom,
  };
}

function sendMessageAndWait(message, expectedType, timeoutMs = 500) {
  return new Promise(resolve => {
    const id = message.requestId;
    let timeoutId;

    const finish = result => {
      clearTimeout(timeoutId);
      channel.removeEventListener('message', onMessage);
      resolve(result);
    };

    const onMessage = event => {
      if (event.data?.type === expectedType && event.data.requestId === id) {
        finish(event.data.success === true);
      }
    };

    channel.addEventListener('message', onMessage);
    timeoutId = setTimeout(() => finish(null), timeoutMs);
    channel.postMessage(message);
  });
}

async function ensureTooltipWidget() {
  if (widgetStarted) return;
  if (startPromise === null) {
    startPromise = zebar.startWidgetPreset(TOOLTIP_WIDGET, TOOLTIP_PRESET)
      .then(() => {
        widgetStarted = true;
      })
      .finally(() => {
        startPromise = null;
      });
  }
  await startPromise;
}

async function showTooltip(target, pointerEvent) {
  const messageText = target.dataset.tooltip?.trim();
  if (!messageText || activeTarget !== target) return;

  try {
    await ensureTooltipWidget();
  } catch (error) {
    console.error('Failed to start Canopy Tooltip:', error);
    return;
  }
  if (activeTarget !== target || !target.isConnected) return;

  const id = `${Date.now()}-${++requestSequence}`;
  activeRequestId = id;
  const payload = {
    type: 'show',
    requestId: id,
    text: messageText,
    ...getPointerPosition(target, pointerEvent),
  };

  let shown = await sendMessageAndWait(payload, 'show-ack');
  if (shown === null && activeTarget === target) {
    shown = await sendMessageAndWait(payload, 'show-ack', 700);
  }

  if (activeTarget !== target) {
    channel.postMessage({ type: 'hide', requestId: id });
    return;
  }
  if (shown !== true) {
    console.warn('Canopy Tooltip did not acknowledge the show request.');
  }
}

function scheduleHide() {
  clearShowTimeout();
  clearHideTimeout();
  hideTimeoutId = setTimeout(() => {
    hideTimeoutId = null;
    activeTarget = null;
    const id = activeRequestId;
    activeRequestId = null;
    channel.postMessage({ type: 'hide', requestId: id });
  }, HIDE_DELAY_MS);
}

function scheduleShow(target, pointerEvent, delay = SHOW_DELAY_MS) {
  clearShowTimeout();
  clearHideTimeout();

  if (activeTarget === target && showTimeoutId === null) return;
  if (activeTarget !== null && activeTarget !== target && activeRequestId !== null) {
    channel.postMessage({ type: 'hide', requestId: activeRequestId });
    activeRequestId = null;
  }
  activeTarget = target;

  showTimeoutId = setTimeout(() => {
    showTimeoutId = null;
    if (!target.isConnected || activeTarget !== target) return;
    showTooltip(target, pointerEvent);
  }, delay);
}

document.addEventListener('pointerover', event => {
  const target = getTooltipTarget(event.target);
  if (!target || !target.dataset.tooltip?.trim()) return;
  if (target === activeTarget) {
    clearHideTimeout();
    return;
  }
  scheduleShow(target, event);
});

document.addEventListener('pointerout', event => {
  const target = getTooltipTarget(event.target);
  if (!target || target.contains(event.relatedTarget)) return;
  if (target === activeTarget) scheduleHide();
});

document.addEventListener('focusin', event => {
  const target = getTooltipTarget(event.target);
  if (!target || !target.dataset.tooltip?.trim()) return;
  scheduleShow(target, null, 120);
});

document.addEventListener('focusout', event => {
  const target = getTooltipTarget(event.target);
  if (!target || target.contains(event.relatedTarget)) return;
  if (target === activeTarget) scheduleHide();
});

document.addEventListener('keydown', event => {
  if (event.key === 'Escape') scheduleHide();
});

document.addEventListener('visibilitychange', () => {
  if (document.hidden) scheduleHide();
});

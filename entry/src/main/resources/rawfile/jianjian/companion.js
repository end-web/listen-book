'use strict';

// Sleepy Cat supplies an authored sleep cycle, hover attention and tap-to-wake.
rive.RuntimeLoader.setWasmUrl('rive.wasm');
rive.RuntimeLoader.setWasmFallbackUrl(null);

const canvas = document.getElementById('companion');
let state = { running: false, reacting: false, expression: -1, dragging: false };
const machine = 'cat_controller';
let hover;
let wake;
let lookX = 48;
let lookY = 56;
let disposed = false;

const player = new rive.Rive({
  src: 'cat.riv',
  artboard: 'Artboard',
  stateMachines: machine,
  canvas,
  autoplay: false,
  isTouchScrollEnabled: true,
  layout: new rive.Layout({ fit: rive.Fit.Contain, alignment: rive.Alignment.Center }),
  onLoad: () => {
    const inputs = player.stateMachineInputs(machine);
    hover = inputs.find(input => input.name === 'is_hovering');
    wake = inputs.find(input => input.name === 'tap_wake');
    player.resizeDrawingSurfaceToCanvas();
    applyState(false, false);
  }
});

function applyLook() {
  if (!hover || disposed || !state.running) return;
  // Page touches and dragging use the artwork's authored hover response.
  hover.value = state.dragging || lookX !== 48 || lookY !== 56;
}

function applyState(startedDragging, startedReacting) {
  if (!hover || disposed) return;
  if (state.running) {
    player.play(machine);
    player.startRendering();
    if (startedDragging || (startedReacting && state.expression !== 3)) {
      wake.fire();
    }
    applyLook();
  } else {
    hover.value = false;
    lookX = 48;
    lookY = 56;
    player.pause(machine);
    player.stopRendering();
  }
}

window.jianjian = {
  update(running, reacting, expression, dragging) {
    const startedDragging = dragging && !state.dragging;
    const startedReacting = reacting && !state.reacting;
    state = { running, reacting, expression, dragging };
    applyState(startedDragging, startedReacting);
  },
  look(x, y) {
    lookX = x;
    lookY = y;
    applyLook();
  },
  dispose() {
    if (disposed) return;
    disposed = true;
    resizeObserver.disconnect();
    player.cleanup();
  }
};

const resizeObserver = new ResizeObserver(() => player.resizeDrawingSurfaceToCanvas());
resizeObserver.observe(canvas);
window.addEventListener('pagehide', () => window.jianjian.dispose(), { once: true });

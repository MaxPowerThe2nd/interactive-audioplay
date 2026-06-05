const chatEl = document.getElementById('chat');
const stateTextEl = document.getElementById('state-text');
const commandButtonsEl = document.getElementById('command-buttons');
const statusTextEl = document.getElementById('status-text');
const commandInput = document.getElementById('command-input');
const sendButton = document.getElementById('send-button');

const commandMap = {
  'Witz erzählen': 'tellJoke',
  'Singen': 'sing',
  'Drohen': 'threaten'
};

const validCommands = Object.keys(commandMap);

let onboardingData = null;
let sceneData = null;
let currentState = 's0';
let currentStateDescription = '';
let knownResponses = new Set();
let isBusy = false;
let currentResponseId = null;
let currentResponseKnown = false;
let skipResponse = false;
let waitingFor = null;
let onboardingActive = true;

async function init() {
  await loadGameData();
  updateStateDisplay();
  renderCommandButtons();
  setStatus('Bereite Textsimulation vor...');
  await playOnboarding();
  await startSceneIntro();
}

async function loadGameData() {
  const [onboardingResp, sceneResp] = await Promise.all([
    fetch('onboarding.json'),
    fetch('schiff_unterdeck.json')
  ]);

  onboardingData = await onboardingResp.json();
  sceneData = await sceneResp.json();

  currentState = 's0';
  currentStateDescription = sceneData.states[currentState]?.description || 'Unbekannter Zustand';
}

function setStatus(text) {
  statusTextEl.textContent = text;
}

function appendLine(type, text) {
  const line = document.createElement('div');
  line.classList.add('chat-line');

  switch (type) {
    case 'held':
      line.classList.add('line-held');
      line.textContent = text;
      break;
    case 'wächter':
      line.classList.add('line-wachter');
      line.textContent = text;
      break;
    case 'system':
      line.classList.add('line-system');
      line.textContent = `[System]: ${text}`;
      break;
    case 'sfx':
      line.classList.add('line-sfx');
      line.textContent = text;
      break;
    case 'music':
      line.classList.add('line-music');
      line.textContent = text;
      break;
    case 'state':
      line.classList.add('line-state');
      line.textContent = text;
      break;
    case 'pause':
      line.classList.add('line-pause');
      line.textContent = text;
      break;
    case 'command_list':
      line.classList.add('line-command-list');
      line.innerHTML = text;
      break;
    default:
      line.textContent = text;
      break;
  }

  chatEl.appendChild(line);
  chatEl.scrollTop = chatEl.scrollHeight;
}

function renderCommandButtons() {
  commandButtonsEl.innerHTML = '';

  const alwaysButtons = ['Befehle'];
  const shouldShowWeiter = isBusy && currentResponseKnown;

  for (const label of [...alwaysButtons, ...validCommands, ...(shouldShowWeiter ? ['Weiter'] : [])]) {
    const button = document.createElement('button');
    button.className = 'command-button';
    button.textContent = label;
    button.disabled = shouldShowWeiter
      ? label !== 'Befehle' && label !== 'Weiter'
      : isBusy && label !== 'Befehle';

    button.addEventListener('click', () => handleCommand(label));
    commandButtonsEl.appendChild(button);
  }
}

function updateStateDisplay() {
  stateTextEl.textContent = `${currentState} — ${currentStateDescription}`;
}

async function playOnboarding() {
  if (!onboardingData?.steps) {
    appendLine('system', 'Kein Onboarding gefunden.');
    return;
  }

  for (const step of onboardingData.steps) {
    onboardingActive = true;
    for (const line of step.lines) {
      await playOnboardingLine(line);
    }

    if (step.waitFor) {
      setStatus(getWaitStatus(step.waitFor));
      waitingFor = step.waitFor;
      renderCommandButtons();
      await waitForInput();
      waitingFor = null;
    }
  }

  appendLine('system', 'Onboarding beendet. Das Spiel beginnt gleich.');
}

function getWaitStatus(waitFor) {
  switch (waitFor) {
    case 'befehle':
      return 'Warte auf Befehl: Befehle';
    case 'any_command':
      return 'Warte auf einen beliebigen Spielbefehl';
    case 'weiter':
      return 'Warte auf Befehl: Weiter';
    default:
      return 'Warte auf Eingabe';
  }
}

function playOnboardingLine(line) {
  return new Promise((resolve) => {
    switch (line.type) {
      case 'system':
        appendLine('system', line.text);
        break;
      case 'sfx': {
        const text = line.displayText || `[SFX: ${line.file}]`;
        appendLine('sfx', text);
        break;
      }
      case 'command_list': {
        const html = `<strong>Verfügbare Befehle:</strong><br>${line.commands
          .map((cmd) => `• ${cmd}`)
          .join('<br>')}`;
        appendLine('command_list', html);
        break;
      }
      default:
        appendLine('system', line.text || '');
    }

    setTimeout(resolve, 500);
  });
}

function waitForInput() {
  return new Promise((resolve) => {
    const observer = setInterval(() => {
      if (!waitingFor) {
        clearInterval(observer);
        resolve();
      }
    }, 100);
  });
}

async function startSceneIntro() {
  onboardingActive = false;
  setStatus('Intro startet...');
  renderCommandButtons();

  const intro = sceneData.intro;
  if (!intro) {
    appendLine('system', 'Keine Szene-Intro-Daten gefunden.');
    setStatus('Spiel bereit');
    return;
  }

  if (Array.isArray(intro.ambience)) {
    for (const ambience of intro.ambience) {
      const message = `[Ambience: ${renderAmbienceText(ambience)}]`;
      appendLine('system', message);
      await sleep(300);
    }
  }

  if (intro.delayMs) {
    appendLine('pause', `... wartet ${intro.delayMs / 1000} s ...`);
    await sleep(intro.delayMs);
  }

  for (const line of intro.lines) {
    await playSceneLine(line);
  }

  appendLine('system', 'Szene-Intro abgeschlossen.');
  setStatus('Spiel bereit');
  isBusy = false;
  updateStateDisplay();
  renderCommandButtons();
}

function renderAmbienceText(ambience) {
  if (ambience.type === 'loop') {
    return `${ambience.file} beginnt`; }
  if (ambience.type === 'random') {
    return `${ambience.file} — random alle ${ambience.intervalMinMs / 1000}-${ambience.intervalMaxMs / 1000}s`; }
  return ambience.file;
}

async function playSceneLine(line) {
  switch (line.type) {
    case 'dialog': {
      const speaker = line.speaker?.toLowerCase();
      if (speaker === 'held') {
        appendLine('held', line.text || '');
      } else if (speaker === 'wächter') {
        appendLine('wächter', line.text || '');
      } else {
        appendLine('system', line.text || '');
      }
      await sleep(700);
      break;
    }
    case 'pause': {
      appendLine('pause', '...');
      await sleep(line.durationMs || 800);
      break;
    }
    case 'sfx': {
      appendLine('sfx', `[SFX: ${line.file}]`);
      await sleep(400);
      break;
    }
    case 'music': {
      appendLine('music', `[Musik: ${line.file}]`);
      await sleep(400);
      break;
    }
    case 'state': {
      const target = line.transition;
      const description = sceneData.states[target]?.description || 'Unbekannt';
      appendLine('state', `[Zustand → ${target}: ${description}]`);
      break;
    }
    default: {
      appendLine('system', line.text || '');
      await sleep(300);
    }
  }
}

function sleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

async function handleCommand(label) {
  const normalized = label.trim();
  if (onboardingActive) {
    await processOnboardingCommand(normalized);
    return;
  }

  if (normalized === 'Befehle') {
    showAvailableCommands();
    return;
  }

  if (isBusy) {
    if (normalized === 'Weiter' && currentResponseKnown) {
      skipResponse = true;
    }
    return;
  }

  if (normalized === 'Weiter') {
    return;
  }

  const commandKey = commandMap[normalized];
  if (!commandKey) {
    await playUnknownCommand();
    return;
  }

  const responseId = `${currentState}_${commandKey}`;
  if (!sceneData.responses[responseId]) {
    await playUnknownCommand();
    return;
  }

  await playResponse(responseId, normalized);
}

async function processOnboardingCommand(command) {
  if (!waitingFor) {
    return;
  }

  if (waitingFor === 'befehle' && command === 'Befehle') {
    showAvailableCommands();
    waitingFor = null;
    setStatus('Onboarding läuft...');
    renderCommandButtons();
    return;
  }

  if (waitingFor === 'any_command' && validCommands.includes(command)) {
    appendLine('system', `Erkannter Befehl: ${command}`);
    waitingFor = null;
    setStatus('Onboarding läuft...');
    renderCommandButtons();
    return;
  }

  if (waitingFor === 'weiter' && command === 'Weiter') {
    appendLine('system', 'Weiter gedrückt.');
    waitingFor = null;
    setStatus('Onboarding läuft...');
    renderCommandButtons();
    return;
  }

  appendLine('system', 'Dieser Eingabe wird noch nicht erwartet.');
}

function showAvailableCommands() {
  const lines = [
    'Verfügbare Spielbefehle:',
    ...validCommands.map((cmd) => `• ${cmd}`),
    'Global: Befehle, Weiter'
  ];
  appendLine('command_list', `<strong>${lines.join('<br>')}</strong>`);
}

async function playUnknownCommand() {
  const response = sceneData.responses['unknown_command'];
  if (!response) {
    appendLine('system', 'Unbekannter Befehl.');
    return;
  }
  await playResponse('unknown_command', 'Unbekannter Befehl', false);
}

async function playResponse(responseId, label, markKnown = true) {
  const response = sceneData.responses[responseId];
  if (!response) {
    appendLine('system', `Antwort ${responseId} fehlt.`);
    return;
  }

  currentResponseId = responseId;
  currentResponseKnown = knownResponses.has(responseId);
  isBusy = true;
  skipResponse = false;
  renderCommandButtons();
  setStatus('Antwort läuft...');

  for (const line of response.lines) {
    if (skipResponse) {
      appendLine('system', '[Dialog übersprungen]');
      break;
    }
    await playSceneLine(line);
    if (line.type === 'state' && line.transition) {
      currentState = line.transition;
      currentStateDescription = sceneData.states[currentState]?.description || 'Unbekannter Zustand';
      updateStateDisplay();
    }
  }

  if (markKnown) {
    knownResponses.add(responseId);
  }

  currentResponseId = null;
  currentResponseKnown = false;
  isBusy = false;
  renderCommandButtons();
  setStatus('Spiel bereit');

  if (currentState === 's3' && sceneData.responses['s3_end']) {
    await sleep(500);
    await playResponse('s3_end', 'Endereignis', false);
  }
}

sendButton.addEventListener('click', () => {
  const value = commandInput.value.trim();
  if (!value) return;
  appendLine('system', `Eingabe: ${value}`);
  commandInput.value = '';
  handleCommand(value);
});

commandInput.addEventListener('keydown', (event) => {
  if (event.key === 'Enter') {
    event.preventDefault();
    sendButton.click();
  }
});

window.addEventListener('DOMContentLoaded', init);

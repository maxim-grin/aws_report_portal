// Cognito's SignUp/InitiateAuth/ConfirmSignUp actions are designed for
// unauthenticated public clients — no AWS SDK, no AWS credentials, just
// plain fetch calls to Cognito's JSON API. Keeps this client dependency-free.

const cfg = window.CLIENT_CONFIG;
const COGNITO_ENDPOINT = `https://cognito-idp.${cfg.region}.amazonaws.com/`;

let idToken = null;
let currentEmail = null;

// ---- DOM refs ----
const el = {
  who: document.getElementById("who"),
  authPill: document.getElementById("authPill"),
  authForm: document.getElementById("authForm"),
  confirmForm: document.getElementById("confirmForm"),
  email: document.getElementById("email"),
  password: document.getElementById("password"),
  confirmCode: document.getElementById("confirmCode"),
  signInBtn: document.getElementById("signInBtn"),
  signUpBtn: document.getElementById("signUpBtn"),
  confirmBtn: document.getElementById("confirmBtn"),
  signOutBtn: document.getElementById("signOutBtn"),
  reportId: document.getElementById("reportId"),
  generateBtn: document.getElementById("generateBtn"),
  downloadRow: document.getElementById("downloadRow"),
  downloadLink: document.getElementById("downloadLink"),
  sendEmailBtn: document.getElementById("sendEmailBtn"),
  log: document.getElementById("log"),
};

function log(message, kind = "") {
  const line = document.createElement("div");
  const ts = new Date().toLocaleTimeString();
  line.innerHTML = `<span class="ts">[${ts}]</span> <span class="${kind}">${escapeHtml(message)}</span>`;
  el.log.appendChild(line);
  el.log.scrollTop = el.log.scrollHeight;
}

function escapeHtml(str) {
  return str.replace(/[&<>"']/g, (c) => ({
    "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;",
  }[c]));
}

function setSignedInUI(email) {
  currentEmail = email;
  if (email) {
    el.who.innerHTML = `<span class="name">Signed in</span><span class="email">${escapeHtml(email)}</span>`;
    el.authPill.textContent = "signed in";
    el.authPill.classList.add("signed-in");
    el.authForm.style.display = "none";
    el.confirmForm.style.display = "none";
    el.signOutBtn.style.display = "block";
    el.generateBtn.disabled = false;
  } else {
    el.who.innerHTML = `<span class="name">Not signed in</span>`;
    el.authPill.textContent = "signed out";
    el.authPill.classList.remove("signed-in");
    el.authForm.style.display = "block";
    el.signOutBtn.style.display = "none";
    el.generateBtn.disabled = true;
    el.sendEmailBtn.disabled = true;
  }
}

// ---- Cognito calls (raw JSON API, no SDK) ----

async function cognitoRequest(action, body) {
  const res = await fetch(COGNITO_ENDPOINT, {
    method: "POST",
    headers: {
      "Content-Type": "application/x-amz-json-1.1",
      "X-Amz-Target": `AWSCognitoIdentityProviderService.${action}`,
    },
    body: JSON.stringify(body),
  });

  const data = await res.json();
  if (!res.ok) {
    throw new Error(data.message || data.__type || `Cognito ${action} failed`);
  }
  return data;
}

async function signUp(email, password) {
  await cognitoRequest("SignUp", {
    ClientId: cfg.userPoolClientId,
    Username: email,
    Password: password,
    UserAttributes: [{ Name: "email", Value: email }],
  });
}

async function confirmSignUp(email, code) {
  await cognitoRequest("ConfirmSignUp", {
    ClientId: cfg.userPoolClientId,
    Username: email,
    ConfirmationCode: code,
  });
}

async function signIn(email, password) {
  const data = await cognitoRequest("InitiateAuth", {
    ClientId: cfg.userPoolClientId,
    AuthFlow: "USER_PASSWORD_AUTH",
    AuthParameters: { USERNAME: email, PASSWORD: password },
  });
  return data.AuthenticationResult.IdToken;
}

// ---- API Gateway calls ----

async function callApi(path, body) {
  log(`POST ${path} ${JSON.stringify(body)}`);
  const res = await fetch(`${cfg.apiGatewayBaseUrl}${path}`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${idToken}`,
    },
    body: JSON.stringify(body),
  });

  const text = await res.text();
  let data;
  try { data = JSON.parse(text); } catch { data = text; }

  if (!res.ok) {
    log(`${res.status} ${res.statusText}: ${text}`, "err");
    throw new Error(`Request failed: ${res.status}`);
  }

  log(`${res.status} OK — ${JSON.stringify(data)}`, "ok");
  return data;
}

// ---- Event handlers ----

el.signUpBtn.addEventListener("click", async () => {
  try {
    await signUp(el.email.value.trim(), el.password.value);
    log("Account created — check email for a confirmation code.", "ok");
    el.authForm.style.display = "none";
    el.confirmForm.style.display = "block";
  } catch (err) {
    log(`Sign up failed: ${err.message}`, "err");
  }
});

el.confirmBtn.addEventListener("click", async () => {
  try {
    await confirmSignUp(el.email.value.trim(), el.confirmCode.value.trim());
    log("Email confirmed — signing in.", "ok");
    idToken = await signIn(el.email.value.trim(), el.password.value);
    setSignedInUI(el.email.value.trim());
  } catch (err) {
    log(`Confirmation failed: ${err.message}`, "err");
  }
});

el.signInBtn.addEventListener("click", async () => {
  try {
    idToken = await signIn(el.email.value.trim(), el.password.value);
    setSignedInUI(el.email.value.trim());
    log(`Signed in as ${el.email.value.trim()}`, "ok");
  } catch (err) {
    log(`Sign in failed: ${err.message}`, "err");
  }
});

el.signOutBtn.addEventListener("click", () => {
  // No server call needed for this test harness — just drop the token.
  // A real app would also call GlobalSignOut to invalidate the refresh
  // token; not needed here since this client never requests one long-term.
  idToken = null;
  setSignedInUI(null);
});

el.generateBtn.addEventListener("click", async () => {
  const reportId = el.reportId.value.trim();
  if (!reportId) {
    log("Enter a report_id first (the DynamoDB sort-key value from seed_dynamodb.py)", "err");
    return;
  }
  el.generateBtn.disabled = true;
  try {
    const data = await callApi("/reports/generate", { report_id: reportId });
    el.downloadLink.href = data.download_url;
    el.downloadLink.textContent = data.download_url;
    el.downloadRow.style.display = "flex";
    el.sendEmailBtn.disabled = false;
    window._lastDownloadUrl = data.download_url;
  } catch (err) {
    // already logged in callApi
  } finally {
    el.generateBtn.disabled = false;
  }
});

el.sendEmailBtn.addEventListener("click", async () => {
  if (!window._lastDownloadUrl) return;
  el.sendEmailBtn.disabled = true;
  try {
    await callApi("/reports/send-report-email", { download_url: window._lastDownloadUrl });
    log("Email dispatch requested.");
  } catch (err) {
    // already logged
  } finally {
    el.sendEmailBtn.disabled = false;
  }
});

setSignedInUI(null);

# Keycloak SSO and role-based access

**Technical IAM | Completed 2 December 2026**

Connect one local approval app to Keycloak using OpenID Connect (OIDC). Both users can see and submit the same approval form. The Flask backend decides who may approve mock request `AR-001`. Each new application session starts with its own pending request.

```mermaid
sequenceDiagram
    participant B as Browser
    participant A as Approval app
    participant K as Keycloak
    B->>A: Open protected page
    A-->>B: Redirect to sign in
    B->>K: Authenticate
    K-->>B: Redirect with authorization code
    B->>A: Deliver code to callback
    A->>K: Exchange code for tokens
    A->>A: Validate ID token and read roles
    B->>A: Submit approval form
    alt Approver role present
        A-->>B: 200 and approved request
    else Employee without approver role
        A-->>B: 403 and pending request
    end
```

## 1. Start Keycloak on your Windows host

1. Use your Windows host for Docker Desktop, Python, the app, and the browser. Start Docker Desktop with Linux containers. Open PowerShell. Run `docker version` and `py -3 --version`. Look for a Docker **Server** section and Python 3.10 or newer.
2. Pick a new lab-only admin password and keep it for the console sign-in. The following command prompts privately. A named volume keeps the realm across container restarts. Ports 8080 and 5000 must be free on your host.

```powershell
$env:KC_BOOTSTRAP_ADMIN_USERNAME = 'labadmin'
$env:KC_BOOTSTRAP_ADMIN_PASSWORD = [pscredential]::new('lab', (Read-Host 'Choose Keycloak lab admin password' -AsSecureString)).GetNetworkCredential().Password
docker run -d --name iam-keycloak -p 127.0.0.1:8080:8080 -v iam-keycloak-data:/opt/keycloak/data -e KC_BOOTSTRAP_ADMIN_USERNAME -e KC_BOOTSTRAP_ADMIN_PASSWORD quay.io/keycloak/keycloak:26.8.2 start-dev
Remove-Item Env:KC_BOOTSTRAP_ADMIN_PASSWORD
docker logs --tail 25 iam-keycloak
```

3. Wait until the server is listening. Open `http://localhost:8080/admin/` and sign in as `labadmin`. On a later day, resume with `docker start iam-keycloak`. The bootstrap credentials apply when the database is first initialised.

## 2. Register the application

1. Open the realm selector or **Manage realms → Create realm**. Enter `iam-lab` and create it. Check the selected realm before creating the client and users.
2. Open **Clients → Create client**. Choose **OpenID Connect** and enter client ID `approval-app`.
3. Under **Capability config**, turn **Client authentication** on and enable **Standard flow**. Turn off **Direct access grants**, **Implicit flow**, and **Service accounts roles**. Leave the Keycloak **Authorization** services switch off. The app implements this lab's role check.
4. Under **Login settings**, enter exactly `http://127.0.0.1:5000/callback` in **Valid redirect URIs** and save. The app uses a server-side code exchange. Leave **Web origins** empty.
5. Open the client's **Credentials** tab. Locate the client secret for step 4 below. Keep passwords, client secrets, cookies, tokens, and callback URLs with authorization codes out of screenshots and Git.

## 3. Define roles, users, and the ID token claim

Reuse two identities from the AD roster as **local Keycloak users**. This host-only realm has its own credentials. Give each user a separate Keycloak password. Ryan is the employee who attempts approval and Jia is the designated approver for this mock request. Her approval authority comes from the explicit `approval-app` client-role assignment.

1. Under **Clients → approval-app → Roles → Create role**, create `employee` and `approver` as two distinct client roles.
2. Open **Users → Create new user**. Create `lab.itsupport.001` and `lab.finance.001` one at a time. Use Ryan Goh (`lab.itsupport.001@example.test`) and Jia Ho (`lab.finance.001@example.test`), respectively. Open **Credentials → Set password**, choose a lab-only password, turn **Temporary** off, and save.
3. For each user, open **Role mapping → Assign role** and select **client roles**. Search for the exact role under `approval-app`. Assign only `employee` to `lab.itsupport.001` and only `approver` to `lab.finance.001`. Confirm the client name next to each role.
4. Open **Clients → approval-app → Client scopes → approval-app-dedicated → Mappers**. Choose **Configure a new mapper** (or **Add mapper → By configuration**) and select **User Client Role**.
5. Set **Name** to `Approval roles`, **Client ID** to `approval-app`, **Token Claim Name** to `lab_roles`, and **Claim JSON Type** to `String`. Leave the role prefix empty. Turn **Multivalued** and **Add to ID token** on. The app only reads the ID token, so the other token destinations can be off. Save.
6. Under **Client scopes → Evaluate** for `approval-app`, select each user and inspect **Generated ID token**. Confirm that `lab_roles` is an array containing the assigned role. If the claim is missing, check the mapper settings. If role scope is restricted, open the dedicated scope's **Scope** tab and explicitly assign both `approval-app` roles there. Save only a written note of the claim names and roles.

## 4. Start the app

1. Open PowerShell in the repository and run the following. The virtual environment stays outside the project. Use the same window for the remaining commands.

```powershell
Set-Location C:\HomeLab\security-projects\iam\keycloak-sso-rbac
$venv = Join-Path $env:LOCALAPPDATA 'iam-approval-lab-venv'
py -3 -m venv $venv
$python = Join-Path $venv 'Scripts\python.exe'
& $python -m pip install -r requirements.txt
$env:LAB_SESSION_KEY = & $python -c "import secrets; print(secrets.token_hex(32))"
$env:LAB_CLIENT_SECRET = [pscredential]::new('lab', (Read-Host 'Paste the approval-app client secret' -AsSecureString)).GetNetworkCredential().Password
& $python .\app.py
```

2. Read [app.py](app.py) alongside the diagram. `/login` starts the authorization code flow with PKCE. In `/callback`, Authlib exchanges the code and validates the ID token using realm discovery. The app copies the username and approval decision into its short-lived signed session. `POST /approve` checks the session role before changing the mock request. The HTML form includes a CSRF token.
3. Use `http://127.0.0.1:5000/` for the app and `http://localhost:8080` for Keycloak throughout. If startup fails, check for a missing environment variable, a port conflict, or a stopped container.

## 5. Run the three tests and collect evidence

1. Keep the admin console in a regular window. Open a **new private browser session**, open Developer Tools → **Network**, and enable **Preserve log**. Visit the app root while signed out. Inspect the redirects and capture the Keycloak sign-in prompt. Crop the address bar and network details from evidence.
2. Sign in as `lab.itsupport.001`. Confirm the displayed username. Click **Approve request**. In Network, select the `POST /approve` entry and record the status. Capture the on-page identity, denial, and pending status.
3. Close **all** private windows to clear both app and Keycloak sessions. Open a new private session, visit the app again and sign in as `lab.finance.001`. Click the same button, record the POST status, and capture the identity and resulting request state.
4. To observe SSO session reuse with this one client, visit `http://127.0.0.1:5000/login` again in the same signed-in session. With a valid Keycloak session, expect to return to the app without entering credentials. Record what happened separately from the three required tests.

| Test | Observed result | Evidence |
| --- | --- | --- |
| Open the app while signed out | The browser displayed the sign-in form for the `iam-lab` realm. | [Keycloak sign-in](Screenshots/01-sign-in-redirect.png,.png) |
| Ryan Goh, employee | `POST /approve` returned **403**. The app displayed **Approval denied** and AR-001 stayed **Pending**. | [Ryan's approval attempt](Screenshots/02-employee-denied.png) |
| Jia Ho, approver | `POST /approve` returned **200**. The app displayed **Approval recorded** and AR-001 became **Approved**. | [Jia's approval](Screenshots/03-approver-approved.png) |
| Reopen `/login` as Jia | The browser returned directly to the app as `lab.finance.001` without a password prompt. This demonstrated reuse of the Keycloak session with the same client. | [Jia signed back in](Screenshots/ReturnJia.png) |

**If a test differs:** An invalid redirect URI usually means the scheme, hostname, port, or path differs from the client registration. For `invalid_client`, recheck the client secret. If both users receive 403, inspect `lab_roles` in **Evaluate** and start a fresh private session after correcting the mapping. A 400 after leaving the form open can indicate an expired session or CSRF token. Sign in again and repeat the request.

## 6. What the lab demonstrated

Keycloak established each user's identity and supplied the assigned client role in the ID token's `lab_roles` claim. Both users saw the approval button, but the Flask backend required the `approver` role on `POST /approve` before it changed AR-001 to **Approved**.

On Jia's return from `/login`, the app showed **Pending** again because the callback starts a fresh mock request in the Flask session. Keycloak could still recognise Jia from its own active session.

The lab configuration specifies Keycloak 26.8.2. The local Python environment used Authlib 1.9.10, Flask 3.1.3, Flask-WTF 1.3.0 and requests 2.34.2.

To stop the lab, press **Ctrl+C** in the Flask terminal and run `docker stop iam-keycloak`.

[Keycloak Docker quickstart](https://www.keycloak.org/getting-started/getting-started-docker) · [Keycloak protocol mappers](https://www.keycloak.org/admin-api/protocol-mappers) · [Authlib web clients](https://docs.authlib.org/en/latest/oauth2/client/web/) · [Flask-WTF form protection](https://flask-wtf.readthedocs.io/en/1.2.x/csrf/)

"""Single-app OIDC and role-based approval lab. Run on the loopback interface."""
import os
from datetime import timedelta

from authlib.integrations.flask_client import OAuth
from flask import Flask, abort, redirect, render_template_string, session, url_for
from flask_wtf.csrf import CSRFProtect

app = Flask(__name__)
app.config.update(
    SECRET_KEY=os.environ["LAB_SESSION_KEY"],
    SESSION_COOKIE_NAME="approval_lab",
    SESSION_COOKIE_SAMESITE="Lax",
    PERMANENT_SESSION_LIFETIME=timedelta(minutes=10),
    SESSION_REFRESH_EACH_REQUEST=False,
)
CSRFProtect(app)
issuer = "http://localhost:8080/realms/iam-lab"
oauth = OAuth(app)
oauth.register(
    name="keycloak",
    client_id="approval-app",
    client_secret=os.environ["LAB_CLIENT_SECRET"],
    server_metadata_url=f"{issuer}/.well-known/openid-configuration",
    client_kwargs={"scope": "openid profile", "code_challenge_method": "S256"},
)

PAGE = """
<!doctype html>
<title>Access request AR-001</title>
<h1>Access request AR-001</h1>
<p>Signed in as <strong>{{ session.user }}</strong></p>
<p>Request status: {{ 'Approved' if session.approved else 'Pending' }}</p>
{% if message %}<p>{{ message }}</p>{% endif %}
<form action="{{ url_for('approve') }}" method="post">
  <input type="hidden" name="csrf_token" value="{{ csrf_token() }}">
  <button type="submit">Approve request</button>
</form>
"""


@app.get("/")
def index():
    if "user" not in session:
        return redirect(url_for("login"))
    return render_template_string(PAGE)


@app.get("/login")
def login():
    return oauth.keycloak.authorize_redirect("http://127.0.0.1:5000/callback")


@app.get("/callback")
def callback():
    token = oauth.keycloak.authorize_access_token()
    claims = token["userinfo"]
    roles = claims.get("lab_roles", [])
    if not isinstance(roles, list):
        abort(403, "Invalid role claim")
    session.clear()
    session.permanent = True
    session["user"] = claims["preferred_username"]
    session["can_approve"] = "approver" in roles
    return redirect(url_for("index"))


@app.post("/approve")
def approve():
    if "user" not in session:
        abort(401)
    if not session.get("can_approve"):
        return render_template_string(PAGE, message="Approval denied."), 403
    session["approved"] = True
    return render_template_string(PAGE, message="Approval recorded."), 200


if __name__ == "__main__":
    app.run(host="127.0.0.1", port=5000)

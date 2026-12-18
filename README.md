# FlatMate

## Preview different screen sizes

With Docker running, open [Device preview](http://127.0.0.1:8097/index.html?preview=1) in Chrome or Edge. Select a phone, foldable, tablet or desktop and use the rotation icon to check landscape. Browser restores the available window size. These presets simulate layout dimensions only.

For live Flutter development on Windows, build the Docker app once as described below. Run one command from the project root. The launcher uses the local SDK in `.sdk\flutter` if present, or Flutter on PATH.

```cmd
.\flatmate.cmd chrome
.\flatmate.cmd edge
.\flatmate.cmd devices
.\flatmate.cmd emulator-5554
```

Replace `emulator-5554` with the Android ID from the devices command. Install Android SDK platform tools and authorize USB debugging for a physical phone. The launcher forwards device port 8096 to Docker port 8097 using ADB. Web debug runs show the preview toolbar automatically and proxy API calls to Docker via `mobile/web_dev_config.yaml`.

## Run locally

If `mobile/build/web/index.html` and `server/target/roomsync-1.jar` already exist, you can start the app without rebuilding. Run `docker compose up -d` from the repository root and open [port 8097](http://127.0.0.1:8097/index.html), or run `./start.ps1` and open [port 8096](http://127.0.0.1:8096/index.html). For a fresh checkout or after code changes, build first using the commands below.

Install Flutter stable, Java 21 and Maven. Run these PowerShell commands from the repository root to build the web app and backend.

```powershell
Push-Location mobile
flutter pub get
flutter build web --no-web-resources-cdn
Pop-Location

mvn -f server/pom.xml package
```

### Run with Docker and PostgreSQL

Start Docker Desktop. From the repository root, create a local database password if you haven't configured one, then start the containers.

```powershell
if (!(Test-Path .env)) {
    Set-Content -Path .env -Value "DB_PASSWORD=$([guid]::NewGuid().ToString('N'))"
}
docker compose up --build -d
docker compose ps
```

Open [FlatMate on port 8097](http://127.0.0.1:8097/index.html). Keep the same `.env` when reusing the PostgreSQL volume.

### Run with local H2

After building the web app and backend above, start the server from the repository root.

```powershell
./start.ps1
```

Open [FlatMate on port 8096](http://127.0.0.1:8096/index.html). Press Ctrl+C in the server terminal to stop it.

## Open the app

- Existing local data stays at http://127.0.0.1:8096/index.html in server/data/local.mv.db (H2). Start with ./start.ps1 from PowerShell.
- Docker runs an independent installation at http://127.0.0.1:8097/index.html with PostgreSQL 16. Accounts and balances are separate. Choose one installation for the whole household.
- Both URLs are private to the current computer. To try two roommates, use a regular and a private browser window on the same URL. A friend on another phone cannot use a loopback link. Sharing with remote users needs a hosted HTTPS installation.

## Add people

1. Register and create a household. Its creator is the administrator. One account can have multiple houses or groups. Under Profile → Houses / Rooms, use Add house or Join with a code, or tap a house to switch. The active house is remembered across sign-ins and shared between sessions. Name and picture sync across houses. Expenses, shopping, roles and chores stay separate.
2. Choose Invite on Home or Profile → Houses / Rooms → Add roommate.
3. For someone who will join immediately, copy the household code. Send it privately. Anyone with this code can join and read household data including shared expense summaries. The roommate registers in the same installation, chooses Join with a code, and enters the code.
4. To include someone without an account, the creator chooses Add by name. They appear in expense splits and chore rotation immediately. The creator may mark their chores done.
5. When a guest wants access, tap their name in Houses / Rooms and copy the personal code. Give this only to that guest. They register and use Join with a code in Houses / Rooms or on the initial welcome screen. The personal code assigns their existing shares and chores and works once. The general code would create a separate seat. Guests must claim their seat before confirming repayments.
6. The creator can remove an unused guest from Houses / Rooms. Registered accounts and guests with recorded activity cannot be removed in this version.

## Daily use

- In HouseMart, add an item or change its status from Inventory. Low and Out show up in Shopping. Claim before shopping. Use the X to release your claim. Bought opens the expense form and saves stock and balances together.
- Expenses supports equal, exact and percentage splits. Enter the full amount paid by you. Exclude people by unchecking them or leaving their exact amount blank. Tap a saved expense for shares and receipt. Only the payer and the people with shares can retrieve receipt images.
- Under Expenses → Bills choose Schedule a bill, set its first due date and expected cost. The Home reminder appears seven days before the due date. Paid opens the split form. Adjust the amount and confirm after paying. This advances the due date one month, respecting shorter months. The creator can stop reminders using the menu next to Paid.
- Expenses → Balances → roommate shows the calculation. Report an external payment after sending it. The recipient confirms in Balances. Tap an unconfirmed repayment to cancel it. FlatMate records payments made outside the app.
- Chores rotate in joining order from the scheduled due date. Select the first person and the number of days between turns.

## Profile and household settings

Profile → Settings includes appearance, hiding the Home balance, profile picture and name, help, private support requests, signing out and switching accounts. Switching signs out first and requires fresh authentication. Appearance and balance masking are device preferences.

In HouseMart choose Specify quantity on an item that is low or out. Type the number you need (1–9999). On Shopping, use + or − on the item card to choose a claim. Zero means all units still available. The buttons wrap in both directions. Other roommates may claim the remainder immediately. Tap Claim, then Bought. Use the minus and plus buttons to set the actual quantity, entering only the total price of the purchased units. A partial purchase releases the unused part of your claim without disturbing other claims. To change a saved claim, open the card and release it first. Without a quantity, Bought restocks the whole item.

Customer care stores requests in the server database. A trusted Docker operator can run ./support.ps1 to review open requests locally and ./support.ps1 -Id <ticket-guid> -Reply "Your reply" to respond. The sender can reopen My requests to read a reply. There is no automatic routing or email delivery. Protect operator access and avoid including secrets in requests or replies.

## Docker operations

The Dockerfile copies the built Flutter web bundle and Spring Boot JAR into a Java 21 runtime. The app container serves both UI and API. The db container is accessible only on the Compose network. Compose keeps PostgreSQL in a named data volume. The local .env holds DB_PASSWORD. Keep it private and retain it when restarting.

    docker compose ps
    docker compose stop
    docker compose start
    docker compose logs --tail 40 app

To rebuild after code changes, repeat the build and Docker commands under **Run locally**. On Windows, stop the standalone Java server before rebuilding if it has the target JAR open.

Run ./smoke.ps1 -base http://127.0.0.1:8097 against development data only. It creates isolated test accounts and a household. Omit -base for H2.

For Android debug, use adb reverse tcp:8096 tcp:8097 to reach the Docker installation and run flutter run in mobile. For H2 use adb reverse tcp:8096 tcp:8096 instead.

## Development limits

Server restarts invalidate sign-ins. WebSocket messages signal refreshes with a 45-second polling fallback. The household and receipts use one versioned JSON document with a database lock. Balances use integer paise. Use sample receipts only. Before production add account recovery, invitation expiry, member departures, private file storage, persistent signing keys, authorized socket subscriptions and migrations. Reminders appear in-app only. Android has not been tested.

## Google sign-in

Without a client ID the app keeps email sign-in and registration available. To enable Google, create a Web application OAuth client in Google Cloud, configure the consent screen and add the exact JavaScript origins you use, such as http://localhost:8097 and http://localhost:8096. Open the app on one of those same origins. Add test users if the OAuth app is in testing.

For Docker add GOOGLE_CLIENT_ID=your-web-client-id.apps.googleusercontent.com to the untracked .env alongside the existing DB_PASSWORD. Run docker compose up -d app. For the local Java process set the GOOGLE_CLIENT_ID environment variable before starting ./start.ps1. Never place the client secret in the app. Android also needs an Android OAuth client with the app package com.example.roomsync and the signing certificate SHA-1 in the same Google Cloud project.

The server validates signed ID tokens against Google keys, checks issuer, audience, expiry and verified email, and identifies accounts by Google's subject ID. Existing password accounts remain separate. Use the original password if the email address was already registered. See https://pub.dev/packages/google_sign_in_web and https://developers.google.com/identity/gsi/web/guides/verify-google-id-token.

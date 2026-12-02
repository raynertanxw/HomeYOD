## Setup instructions
This project assumes you are using Tailscale to connect your devices.
SSL support for HTTPS mode comes from tailscale. Check the instructions in the template.env for details.

If you wish to use the native iOS app, simply switch the team to your developer account, build and run.
The native app uses core modules and does not have additional dependencies for simplification. Feel free to optimise and modify it as you see fit!

### 1. Install prerequisites

On the device that you want to run, make sure you have the following installed:
- Docker for your device
- Tailscale (for connectivity plus the https certificates)

### 2. Create the environment file

From this repository's root:
- Make a copy of `template.env` and name it `.env`

Edit `.env`:
- Follow the template's instructions for generating your tailscale ssl certs. You may shift the ssl certs to somewhere safer if that is your preference. Just make sure this .env file has the absolute path to it.
    - Make sure you also chown and chmod the crt and key files to prevent docker permissions issues.
````bash
sudo chown "$USER":staff ~/<device>.<tailnet>.ts.net.*
chmod 644 ~/<device>.<tailnet>.ts.net.*
````
- If you do not want to use HTTPs then make sure you set `APP_ENV=dev` and leave `SSL_CERT_PATH` and `SSL_KEY_PATH` empty.
- `HOST_DATA_DIR` is where on your host machine that you want docker to save files to (this gives control to where you want the large downlaoded video files to live in. It's also where the database and subtitles and thumbnail data live in as well. This is useful for example in raspberry pi setups where you want to direct storage to an external HDD instead of defaulting to docker volumes etc.) This path must be absolute path.
- If you want to run multiple instances of the HomeYOD backend on the same machine, modify the `COMPOSE_PROJECT_NAME`, `HOST_DATA_DIR`, `MEDIA_SERVER_PORT`, and `WEB_PORT` to be different. So that the docker container names, video database, and ports do not clash. 

Ensure that you NEVER commit the .env file nor .crt or .key for your security. You can always regenrate them again.

### 3. Check the Compose configuration

Run:

````bash
docker compose config
````

Confirm that:

- `HOST_DATA_DIR` resolves to the intended directory
- The certificate and key paths exist (unless you are not using HTTPS)
- No values still contain `yourusername`
- Docker does not report missing bind-mount files

The compose file expects both certificate files to exist. The fallback `dummy.crt` and `dummy.key` files are fake default values. THEY DO NOT EXIST! If intended to not use HTTPS, make sure you set `APP_ENV=dev`

### 4. Build and start the application

From the repository root:

````bash
docker compose up -d --build
````

This starts:

- Backend API: `http://localhost:10800`
- Web interface: `http://localhost:10803`

The backend stores its database, library, temporary jobs, and downloaded media under `/app/data`, mapped from `HOST_DATA_DIR`.

### 5. Check that it is running

````bash
docker compose ps
docker compose logs -f
````

To inspect one service:

````bash
docker compose logs -f media-server
docker compose logs -f web
````

Open the web interface at:

```
http://localhost:10803
```

If HTTPS is configured by the web container, use the Tailscale hostname and the HTTPS port/configuration shown in the container logs.

### 6. Stop or restart

Stop the containers:

````bash
docker compose down
````

Restart after configuration changes:

````bash
docker compose up -d --build
````

The `restart: unless-stopped` setting causes both services to restart automatically unless explicitly stopped.


# NOTES
- Most of the BE (golang) and FE (vue) code were AI generated. Feel free to comb through and modify them in a fork as you see fit.
- Only the iOS native app has been more finely audited and refactored after AI generation. (i.e. more human care was given to it).
- There are no current plans for android native app.
- Do not intend to actively maintain this repository, please fork and modify as you see fit. (i.e. won't be actively entertaining PR suggestions, though feel free to do it).
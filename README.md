# MyWeatherApi — .NET 8 Web API with GitHub Actions CI/CD to EC2

A minimal ASP.NET Core 8 Web API auto-deployed to an Ubuntu EC2 instance via
GitHub Actions on every push to `main`. Nginx sits in front as a reverse proxy.

---

## Project Structure

```
dotnet-api/
├── .github/
│   └── workflows/
│       └── deploy.yml          # CI/CD pipeline
├── MyWeatherApi/
│   ├── Controllers/
│   │   └── WeatherForecastController.cs
│   ├── MyWeatherApi.csproj
│   ├── Program.cs
│   ├── appsettings.json
│   └── appsettings.Production.json
├── myweatherapi.service        # systemd unit  (copy to EC2)
├── nginx-myweatherapi.conf     # Nginx site config (copy to EC2)
└── README.md
```

---

## API Endpoints

| Method | Route                         | Description                  |
|--------|-------------------------------|------------------------------|
| GET    | `/WeatherForecast`            | 5-day random forecast        |
| GET    | `/WeatherForecast/health`     | Health-check                 |
| GET    | `/swagger`                    | Swagger UI                   |

---

## One-Time EC2 Setup

SSH into your instance and run these commands **once** before the first deploy.

### 1 — Install .NET 8 Runtime

```bash
sudo apt-get update && sudo apt-get install -y dotnet-runtime-8.0
```

If the package isn't found:
```bash
wget https://packages.microsoft.com/config/ubuntu/22.04/packages-microsoft-prod.deb -O packages-microsoft-prod.deb
sudo dpkg -i packages-microsoft-prod.deb
sudo apt-get update && sudo apt-get install -y dotnet-runtime-8.0
```

### 2 — Install Nginx

```bash
sudo apt-get install -y nginx
```

### 3 — Register the systemd service

```bash
sudo cp myweatherapi.service /etc/systemd/system/myweatherapi.service
sudo systemctl daemon-reload
sudo systemctl enable myweatherapi
```

### 4 — Configure Nginx

```bash
sudo cp nginx-myweatherapi.conf /etc/nginx/sites-available/myweatherapi
sudo ln -s /etc/nginx/sites-available/myweatherapi /etc/nginx/sites-enabled/myweatherapi
sudo rm -f /etc/nginx/sites-enabled/default        # remove default site
sudo nginx -t                                       # verify config
sudo systemctl restart nginx
```

### 5 — Open EC2 Security Group ports

In the AWS Console → EC2 → Security Groups, add inbound rules:
- **HTTP  port 80**  — Source: 0.0.0.0/0
- **SSH   port 22**  — Source: your IP

---

## GitHub Repository Secrets

Go to **Settings → Secrets and variables → Actions** in your repo and add:

| Secret name   | Value                                              |
|---------------|----------------------------------------------------|
| `EC2_HOST`    | Your EC2 public IP or DNS (e.g. `13.x.x.x`)       |
| `EC2_USER`    | `ubuntu` (or `ec2-user` for Amazon Linux)          |
| `EC2_SSH_KEY` | Contents of your `.pem` private key file           |

To get the PEM key contents:
```bash
cat ~/your-key.pem
```
Copy everything including `-----BEGIN RSA PRIVATE KEY-----` lines.

---

## Push to GitHub

```bash
cd dotnet-api
git init
git add .
git commit -m "Initial commit: MyWeatherApi with CI/CD"
git branch -M main
git remote add origin https://github.com/YOUR_USERNAME/YOUR_REPO.git
git push -u origin main
```

The GitHub Actions workflow triggers automatically on every push to `main`.

---

## Verify the Deployment

```bash
# On EC2 — check service status
sudo systemctl status myweatherapi

# Check logs
sudo journalctl -u myweatherapi -f

# Test locally on EC2
curl http://localhost:5000/WeatherForecast/health

# Test via Nginx (from your machine)
curl http://<EC2_PUBLIC_IP>/WeatherForecast/health
```

---

## How It Works

```
GitHub Push (main)
      │
      ▼
GitHub Actions Runner
  ├── dotnet restore / build / publish
  ├── tar.gz the publish output
  ├── SCP → /tmp/myweatherapi.tar.gz on EC2
  └── SSH script:
        ├── systemctl stop myweatherapi
        ├── extract to /var/www/myweatherapi
        └── systemctl start myweatherapi
                │
                ▼
         EC2 Ubuntu Instance
           ┌──────────────┐
           │  systemd     │  manages the .NET process
           │  .NET 8 app  │  binds to localhost:5000
           └──────┬───────┘
                  │ reverse proxy
           ┌──────▼───────┐
           │    Nginx     │  listens on port 80
           └──────────────┘
                  │
                  ▼
             Public Internet
```

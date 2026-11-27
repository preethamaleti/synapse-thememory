# Deploying Synapse to Vercel 🚀

The project is configured for **zero-config native deployment on Vercel**. Everything—including the landing page, DMG binary downloads, download counter telemetry, and the secret owner dashboard—works out of the box.

---

## 🌟 Quick Deploy (2 Options)

### Option 1: Via Vercel Dashboard (Recommended)
1. Push this repository to your **GitHub** account:
   ```bash
   git add .
   git commit -m "Configure native Vercel deployment with serverless download tracking"
   git push origin main
   ```
2. Go to [vercel.com/new](https://vercel.com/new).
3. Import your **`Smart-ClipBoard`** (or `synapse`) repository.
4. Keep all default settings:
   - **Framework Preset**: `Other` (detected automatically)
   - **Root Directory**: `./` (or `website` — both work)
   - **Build Command**: `echo 'Production assets ready'` (or none)
   - **Output Directory**: default
5. Click **Deploy**.

---

### Option 2: Via Vercel CLI (Instant Terminal Deploy)
You can deploy directly from your Mac terminal in seconds:

```bash
# In the project root:
npx vercel
```
- Follow the prompt to log in / link your project.
- To deploy straight to production:
```bash
npx vercel --prod
```

---

## ⚙️ Architecture & Features on Vercel

| Path | Handler / Target | Description |
| :--- | :--- | :--- |
| `/` | `website/index.html` | Apple-inspired interactive product showcase & simulator |
| `/downloads/Synapse-1.0.0.dmg` | Static DMG File (2.6 MB) | Fast CDN-cached direct download with `Content-Disposition: attachment` |
| `/api/download` | `api/download.js` | Serverless telemetry counter: logs geolocation/device & redirects to DMG |
| `/api/metrics` | `api/metrics.js` | Protected metrics endpoint (Key: `synapse2026`) |

---

## 🔑 Environment Variables (Optional)

In your Vercel Project Settings → **Environment Variables**:

| Variable | Default Value | Description |
| :--- | :--- | :--- |
| `METRICS_SECRET_KEY` | `synapse2026` | Secret key used to view download metrics |

---

## 🔒 Secret Owner Download Counter on Live Site

To check live downloads on your deployed Vercel site:
1. Open your live Vercel site URL.
2. **Triple-click** the **Synapse** logo in the top navbar (it will click silently).
3. Type `synapse` or `synapse2026` anywhere on your keyboard.
4. A glowing glass pill appears in the top-right corner displaying your exact live download count!

using System;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.NetworkInformation;
using System.Runtime.InteropServices;
using System.Security.Principal;
using System.ServiceProcess;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace DPIbloxTray
{
    static class NativeMethods
    {
        [DllImport("user32.dll", CharSet = CharSet.Auto)]
        public static extern bool DestroyIcon(IntPtr handle);
    }

    class TrayApp : ApplicationContext
    {
        private readonly string _rootDir;
        private readonly string _byedpiDir;
        private readonly string _scriptsDir;
        private readonly string _ciadpiExe;
        private readonly string _singboxExe;
        private readonly string _singboxCfg;
        private readonly string _strategyFile;

        private readonly NotifyIcon _trayIcon;
        private readonly ContextMenuStrip _menu;
        private readonly ToolStripMenuItem _miHeader;
        private readonly ToolStripMenuItem _miToggle;
        private readonly ToolStripMenuItem _miRestart;
        private readonly ToolStripMenuItem _miTest;
        private readonly ToolStripMenuItem _miRetest;
        private readonly ToolStripMenuItem _miAutostart;
        private readonly ToolStripMenuItem _miStatus;
        private readonly ToolStripMenuItem _miOpenFolder;
        private readonly ToolStripMenuItem _miExit;

        private readonly System.Windows.Forms.Timer _watchdogTimer;
        private bool _desiredActive = true;
        private bool _busy = false;
        private Icon _currentIcon = null;
        private int _lastIconState = -1; // 0=stopped, 1=partial, 2=active

        private const string ServiceName = "ProxiFyreService";
        private const string TaskTunnelName = "DPIblox-Tunnel";
        private const string TaskTrayName = "DPIblox-Tray";
        private const int PortCiadpi = 8848;
        private const int PortSingbox = 8849;

        public TrayApp(bool noAutostart)
        {
            _rootDir = AppDomain.CurrentDomain.BaseDirectory.TrimEnd('\\');
            _byedpiDir = Path.Combine(_rootDir, "byedpi");
            _scriptsDir = Path.Combine(_rootDir, "scripts");
            _ciadpiExe = Path.Combine(_byedpiDir, "ciadpi.exe");
            _singboxExe = Path.Combine(_byedpiDir, "sing-box.exe");
            _singboxCfg = Path.Combine(_byedpiDir, "sing-box.json");
            _strategyFile = Path.Combine(_byedpiDir, "strategy.txt");

            _menu = new ContextMenuStrip();

            _miHeader = new ToolStripMenuItem("DPIblox v2.0 — Baslatiliyor...") { Enabled = false };
            _miToggle = new ToolStripMenuItem("Korumayi Durdur", null, OnToggleClick);
            _miRestart = new ToolStripMenuItem("Tuneli Yeniden Baslat", null, OnRestartClick);
            _miTest = new ToolStripMenuItem("Baglanti Testi (Discord + Roblox)", null, OnTestClick);
            _miRetest = new ToolStripMenuItem("Stratejiyi Yeniden Bul", null, OnRetestClick);
            _miStatus = new ToolStripMenuItem("Durum ve RAM Bilgisi", null, OnStatusClick);
            _miAutostart = new ToolStripMenuItem("Windows Acilisinda Baslat", null, OnAutostartClick);
            _miOpenFolder = new ToolStripMenuItem("Klasoru Ac", null, OnOpenFolderClick);
            _miExit = new ToolStripMenuItem("Cikis (Arka Plani Kapat)", null, OnExitClick);

            _menu.Items.Add(_miHeader);
            _menu.Items.Add(new ToolStripSeparator());
            _menu.Items.Add(_miToggle);
            _menu.Items.Add(_miRestart);
            _menu.Items.Add(_miTest);
            _menu.Items.Add(_miRetest);
            _menu.Items.Add(new ToolStripSeparator());
            _menu.Items.Add(_miStatus);
            _menu.Items.Add(_miAutostart);
            _menu.Items.Add(_miOpenFolder);
            _menu.Items.Add(new ToolStripSeparator());
            _menu.Items.Add(_miExit);

            _trayIcon = new NotifyIcon
            {
                ContextMenuStrip = _menu,
                Text = "DPIblox — Baslatiliyor...",
                Visible = true
            };
            _trayIcon.DoubleClick += OnStatusClick;
            SetTrayIconState(1);

            _watchdogTimer = new System.Windows.Forms.Timer { Interval = 8000 };
            _watchdogTimer.Tick += OnWatchdogTick;
            _watchdogTimer.Start();

            if (!noAutostart)
            {
                _desiredActive = true;
                Task.Run(() => EnsureStarted(false));
            }
            else
            {
                _desiredActive = IsPortListening(PortSingbox);
                RefreshUi();
            }
        }

        private static bool IsAdministrator()
        {
            try
            {
                using (var id = WindowsIdentity.GetCurrent())
                {
                    return new WindowsPrincipal(id).IsInRole(WindowsBuiltInRole.Administrator);
                }
            }
            catch { return false; }
        }

        private static bool IsPortListening(int port)
        {
            try
            {
                var props = IPGlobalProperties.GetIPGlobalProperties();
                return props.GetActiveTcpListeners().Any(ep => ep.Port == port);
            }
            catch { return false; }
        }

        private static ServiceControllerStatus? GetServiceStatus()
        {
            try
            {
                using (var sc = new ServiceController(ServiceName))
                {
                    return sc.Status;
                }
            }
            catch { return null; }
        }

        private string ReadStrategy()
        {
            try
            {
                if (File.Exists(_strategyFile))
                {
                    var s = File.ReadAllText(_strategyFile, Encoding.UTF8).Trim();
                    if (!string.IsNullOrEmpty(s)) return s;
                }
            }
            catch { }
            return "-r 1+s";
        }

        private void EnsureStarted(bool showBalloon)
        {
            if (_busy) return;
            _busy = true;
            try
            {
                if (!File.Exists(_ciadpiExe) || !File.Exists(_singboxExe) || !File.Exists(_singboxCfg))
                {
                    ShowBalloon("DPIblox", "byedpi dosyalari eksik! Lutfen 1-Kurulum.bat dosyasini calistirin.", ToolTipIcon.Warning);
                    return;
                }

                // 1. Start ciadpi if port 8848 not listening
                if (!IsPortListening(PortCiadpi))
                {
                    var strat = ReadStrategy();
                    StartHidden(_ciadpiExe, strat + " -p " + PortCiadpi, _byedpiDir);
                    WaitForPort(PortCiadpi, 3000);
                }

                // 2. Start sing-box if port 8849 not listening
                if (!IsPortListening(PortSingbox))
                {
                    StartHidden(_singboxExe, "run -c \"" + _singboxCfg + "\"", _byedpiDir);
                    WaitForPort(PortSingbox, 3000);
                }

                // 3. Ensure ProxiFyreService is running
                EnsureServiceRunning();

                if (showBalloon)
                {
                    bool ok = IsPortListening(PortCiadpi) && IsPortListening(PortSingbox) && GetServiceStatus() == ServiceControllerStatus.Running;
                    ShowBalloon(
                        "DPIblox",
                        ok ? "Aktif! Discord, Roblox ve Roblox Studio hazir." : "Baslatildi ancak bazi bilesenler eksik olabilir (Durum'u kontrol edin).",
                        ok ? ToolTipIcon.Info : ToolTipIcon.Warning
                    );
                }
            }
            catch (Exception ex)
            {
                ShowBalloon("DPIblox Hatasi", ex.Message, ToolTipIcon.Error);
            }
            finally
            {
                _busy = false;
                RefreshUi();
            }
        }

        private void StopAll(bool showBalloon)
        {
            if (_busy) return;
            _busy = true;
            try
            {
                StopService();
                KillProcessByName("sing-box");
                KillProcessByName("ciadpi");
                Thread.Sleep(300);

                if (showBalloon)
                {
                    ShowBalloon("DPIblox", "Koruma durduruldu. Tum trafik normal internete dondu.", ToolTipIcon.Info);
                }
            }
            catch (Exception ex)
            {
                ShowBalloon("DPIblox Hatasi", ex.Message, ToolTipIcon.Error);
            }
            finally
            {
                _busy = false;
                RefreshUi();
            }
        }

        private void EnsureServiceRunning()
        {
            var status = GetServiceStatus();
            if (status == null || status == ServiceControllerStatus.Running) return;

            if (IsAdministrator())
            {
                using (var sc = new ServiceController(ServiceName))
                {
                    if (sc.Status == ServiceControllerStatus.Stopped || sc.Status == ServiceControllerStatus.Paused)
                    {
                        sc.Start();
                        sc.WaitForStatus(ServiceControllerStatus.Running, TimeSpan.FromSeconds(8));
                    }
                }
            }
            else
            {
                RunElevated("sc.exe", "start " + ServiceName);
                Thread.Sleep(1200);
            }
        }

        private void StopService()
        {
            var status = GetServiceStatus();
            if (status == null || status == ServiceControllerStatus.Stopped) return;

            if (IsAdministrator())
            {
                using (var sc = new ServiceController(ServiceName))
                {
                    if (sc.Status == ServiceControllerStatus.Running)
                    {
                        sc.Stop();
                        sc.WaitForStatus(ServiceControllerStatus.Stopped, TimeSpan.FromSeconds(8));
                    }
                }
            }
            else
            {
                RunElevated("sc.exe", "stop " + ServiceName);
                Thread.Sleep(1200);
            }
        }

        private static void StartHidden(string exe, string args, string workDir)
        {
            var psi = new ProcessStartInfo
            {
                FileName = exe,
                Arguments = args,
                WorkingDirectory = workDir,
                UseShellExecute = false,
                CreateNoWindow = true,
                WindowStyle = ProcessWindowStyle.Hidden
            };
            Process.Start(psi);
        }

        private static void RunElevated(string exe, string args)
        {
            try
            {
                var psi = new ProcessStartInfo
                {
                    FileName = exe,
                    Arguments = args,
                    Verb = "runas",
                    UseShellExecute = true,
                    WindowStyle = ProcessWindowStyle.Hidden
                };
                var p = Process.Start(psi);
                if (p != null) p.WaitForExit(10000);
            }
            catch { }
        }

        private static void KillProcessByName(string name)
        {
            try
            {
                foreach (var p in Process.GetProcessesByName(name))
                {
                    try { p.Kill(); } catch { }
                    try { p.Dispose(); } catch { }
                }
            }
            catch { }
        }

        private static bool WaitForPort(int port, int timeoutMs)
        {
            var sw = Stopwatch.StartNew();
            while (sw.ElapsedMilliseconds < timeoutMs)
            {
                if (IsPortListening(port)) return true;
                Thread.Sleep(150);
            }
            return IsPortListening(port);
        }

        private static bool IsAutostartEnabled()
        {
            try
            {
                var psi = new ProcessStartInfo
                {
                    FileName = "schtasks.exe",
                    Arguments = "/Query /TN \"" + TaskTrayName + "\"",
                    UseShellExecute = false,
                    CreateNoWindow = true,
                    RedirectStandardOutput = true,
                    RedirectStandardError = true
                };
                using (var p = Process.Start(psi))
                {
                    p.WaitForExit(3000);
                    return p.ExitCode == 0;
                }
            }
            catch { return false; }
        }

        private void OnWatchdogTick(object sender, EventArgs e)
        {
            if (_busy) return;
            Task.Run(() =>
            {
                if (_desiredActive)
                {
                    bool p8848 = IsPortListening(PortCiadpi);
                    bool p8849 = IsPortListening(PortSingbox);
                    if (!p8848 || !p8849)
                    {
                        EnsureStarted(false);
                        return;
                    }
                }
                RefreshUi();
            });
        }

        private void OnToggleClick(object sender, EventArgs e)
        {
            if (_busy) return;
            if (_desiredActive)
            {
                _desiredActive = false;
                Task.Run(() => StopAll(true));
            }
            else
            {
                _desiredActive = true;
                Task.Run(() => EnsureStarted(true));
            }
        }

        private void OnRestartClick(object sender, EventArgs e)
        {
            if (_busy) return;
            _desiredActive = true;
            Task.Run(() =>
            {
                StopAll(false);
                Thread.Sleep(400);
                EnsureStarted(true);
            });
        }

        private void OnTestClick(object sender, EventArgs e)
        {
            Task.Run(() =>
            {
                ShowBalloon("DPIblox", "Discord ve Roblox baglantisi test ediliyor...", ToolTipIcon.Info);
                string dUpd = TestUrl("https://updates.discord.com/distributions/app/manifests/latest?channel=stable&platform=win&arch=x64");
                string dApi = TestUrl("https://discord.com/api/v9/experiments");
                string rWeb = TestUrl("https://www.roblox.com/");
                string rApi = TestUrl("https://apis.roblox.com/");

                string summary =
                    "Discord Update : " + dUpd + "\n" +
                    "Discord API    : " + dApi + "\n" +
                    "Roblox Web     : " + rWeb + "\n" +
                    "Roblox API     : " + rApi;

                bool allOk = dUpd.StartsWith("OK") && dApi.StartsWith("OK") && rWeb.StartsWith("OK") && rApi.StartsWith("OK");
                ShowBalloon(
                    allOk ? "DPIblox Test: BASARILI" : "DPIblox Test: SORUN VAR",
                    summary,
                    allOk ? ToolTipIcon.Info : ToolTipIcon.Warning
                );
            });
        }

        private static string TestUrl(string url)
        {
            try
            {
                var psi = new ProcessStartInfo
                {
                    FileName = "curl.exe",
                    Arguments = "-I -sS --socks5 127.0.0.1:8849 --connect-timeout 4 --max-time 6 \"" + url + "\"",
                    UseShellExecute = false,
                    CreateNoWindow = true,
                    RedirectStandardOutput = true,
                    RedirectStandardError = true
                };
                using (var p = Process.Start(psi))
                {
                    string outStr = p.StandardOutput.ReadToEnd();
                    string errStr = p.StandardError.ReadToEnd();
                    p.WaitForExit(7000);
                    string firstLine = (outStr ?? "").Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries).FirstOrDefault() ?? "";
                    if (firstLine.StartsWith("HTTP/"))
                        return "OK (" + firstLine.Trim() + ")";
                    string errLine = (errStr ?? "").Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries).FirstOrDefault() ?? "Zaman asimi";
                    return "HATA (" + errLine + ")";
                }
            }
            catch (Exception ex)
            {
                return "HATA (" + ex.Message + ")";
            }
        }

        private void OnRetestClick(object sender, EventArgs e)
        {
            string scriptPath = Path.Combine(_scriptsDir, "setup-standalone.ps1");
            if (!File.Exists(scriptPath))
            {
                MessageBox.Show("setup-standalone.ps1 bulunamadi.", "DPIblox", MessageBoxButtons.OK, MessageBoxIcon.Warning);
                return;
            }
            Task.Run(() =>
            {
                StopAll(false);
                var psi = new ProcessStartInfo
                {
                    FileName = "powershell.exe",
                    Arguments = "-NoProfile -ExecutionPolicy Bypass -File \"" + scriptPath + "\" -ForceRetest",
                    UseShellExecute = true
                };
                var p = Process.Start(psi);
                if (p != null) p.WaitForExit();
                _desiredActive = true;
                EnsureStarted(true);
            });
        }

        private void OnAutostartClick(object sender, EventArgs e)
        {
            string autostartScript = Path.Combine(_scriptsDir, "manage-autostart.ps1");
            if (!File.Exists(autostartScript))
            {
                MessageBox.Show("manage-autostart.ps1 bulunamadi.", "DPIblox", MessageBoxButtons.OK, MessageBoxIcon.Warning);
                return;
            }
            bool currentlyEnabled = IsAutostartEnabled();
            string modeArg = currentlyEnabled ? "-Disable" : "-Enable";
            Task.Run(() =>
            {
                if (IsAdministrator())
                {
                    var psi = new ProcessStartInfo
                    {
                        FileName = "powershell.exe",
                        Arguments = "-NoProfile -ExecutionPolicy Bypass -File \"" + autostartScript + "\" " + modeArg,
                        UseShellExecute = false,
                        CreateNoWindow = true
                    };
                    var p = Process.Start(psi);
                    if (p != null) p.WaitForExit(10000);
                }
                else
                {
                    RunElevated("powershell.exe", "-NoProfile -ExecutionPolicy Bypass -File \"" + autostartScript + "\" " + modeArg);
                }
                RefreshUi();
                bool nowEnabled = IsAutostartEnabled();
                ShowBalloon("DPIblox Otomatik Baslatma", nowEnabled ? "Windows acilisinda otomatik baslatma ACIK." : "Windows acilisinda otomatik baslatma KAPALI.", ToolTipIcon.Info);
            });
        }

        private void OnStatusClick(object sender, EventArgs e)
        {
            bool p8848 = IsPortListening(PortCiadpi);
            bool p8849 = IsPortListening(PortSingbox);
            var svcStatus = GetServiceStatus();
            string strat = ReadStrategy();

            double ramCiadpi = GetProcessRamMb("ciadpi");
            double ramSingbox = GetProcessRamMb("sing-box");
            double ramProxiFyre = GetProcessRamMb("ProxiFyre");
            double ramTray = Math.Round(Process.GetCurrentProcess().WorkingSet64 / (1024.0 * 1024.0), 1);
            double totalRam = Math.Round(ramCiadpi + ramSingbox + ramProxiFyre + ramTray, 1);

            string info =
                "DPIblox v2.0 — Birlesik Sistem (Discord + Roblox + Studio)\n" +
                "--------------------------------------------------\n" +
                "ByeDPI (Port 8848)   : " + (p8848 ? "Calisiyor" : "Kapali") + " (" + ramCiadpi.ToString("0.0") + " MB)\n" +
                "sing-box (Port 8849) : " + (p8849 ? "Calisiyor" : "Kapali") + " (" + ramSingbox.ToString("0.0") + " MB)\n" +
                "ProxiFyreService     : " + (svcStatus.HasValue ? svcStatus.Value.ToString() : "Kurulu Degil") + " (" + ramProxiFyre.ToString("0.0") + " MB)\n" +
                "DPIblox Tepsi (Tray) : Calisiyor (" + ramTray.ToString("0.0") + " MB)\n" +
                "--------------------------------------------------\n" +
                "Toplam RAM Kullanimi : ~" + totalRam.ToString("0.0") + " MB\n" +
                "Aktif Strateji       : " + strat + "\n" +
                "Otomatik Baslatma    : " + (IsAutostartEnabled() ? "Acik" : "Kapali") + "\n" +
                "Yonetici Yetkisi     : " + (IsAdministrator() ? "Evet (UAC'siz kontrol)" : "Hayir") + "\n\n" +
                "Diger oyunlara (CS2, Valorant, LoL vb.) etkisi: 0 ms (Whitelist)";

            MessageBox.Show(info, "DPIblox Durum", MessageBoxButtons.OK, MessageBoxIcon.Information);
        }

        private static double GetProcessRamMb(string name)
        {
            double total = 0;
            try
            {
                foreach (var p in Process.GetProcessesByName(name))
                {
                    try { total += p.WorkingSet64 / (1024.0 * 1024.0); } catch { }
                    try { p.Dispose(); } catch { }
                }
            }
            catch { }
            return Math.Round(total, 1);
        }

        private void OnOpenFolderClick(object sender, EventArgs e)
        {
            try { Process.Start("explorer.exe", _rootDir); } catch { }
        }

        private void OnExitClick(object sender, EventArgs e)
        {
            _desiredActive = false;
            _watchdogTimer.Stop();
            StopAll(false);
            _trayIcon.Visible = false;
            _trayIcon.Dispose();
            if (_currentIcon != null)
            {
                IntPtr h = _currentIcon.Handle;
                _currentIcon.Dispose();
                NativeMethods.DestroyIcon(h);
            }
            ExitThread();
        }

        private void RefreshUi()
        {
            if (_menu.InvokeRequired)
            {
                try { _menu.BeginInvoke((Action)RefreshUi); } catch { }
                return;
            }

            bool p8848 = IsPortListening(PortCiadpi);
            bool p8849 = IsPortListening(PortSingbox);
            bool svcOk = GetServiceStatus() == ServiceControllerStatus.Running;
            bool autostart = IsAutostartEnabled();

            int state;
            string statusText;
            if (p8848 && p8849 && svcOk)
            {
                state = 2;
                statusText = "Aktif (Discord + Roblox + Studio)";
            }
            else if (p8848 || p8849 || svcOk)
            {
                state = 1;
                statusText = "Kismi Calisiyor";
            }
            else
            {
                state = 0;
                statusText = "Durduruldu";
            }

            SetTrayIconState(state);
            _miHeader.Text = "DPIblox v2.0 — " + statusText;
            _miToggle.Text = _desiredActive ? "Korumayi Durdur" : "Korumayi Baslat";
            _miAutostart.Checked = autostart;

            string tip = "DPIblox — " + statusText;
            if (tip.Length > 63) tip = tip.Substring(0, 63);
            _trayIcon.Text = tip;
        }

        private void ShowBalloon(string title, string text, ToolTipIcon icon)
        {
            try
            {
                if (_menu.InvokeRequired)
                {
                    _menu.BeginInvoke((Action)(() => _trayIcon.ShowBalloonTip(3500, title, text, icon)));
                }
                else
                {
                    _trayIcon.ShowBalloonTip(3500, title, text, icon);
                }
            }
            catch { }
        }

        private void SetTrayIconState(int state)
        {
            if (_lastIconState == state && _currentIcon != null) return;
            _lastIconState = state;

            Color bg;
            if (state == 2) bg = Color.FromArgb(34, 197, 94);       // Green
            else if (state == 1) bg = Color.FromArgb(245, 158, 11); // Amber
            else bg = Color.FromArgb(148, 163, 184);                // Slate Gray

            using (var bmp = new Bitmap(32, 32))
            using (var g = Graphics.FromImage(bmp))
            {
                g.SmoothingMode = SmoothingMode.AntiAlias;
                g.Clear(Color.Transparent);

                using (var brush = new SolidBrush(bg))
                using (var border = new Pen(Color.FromArgb(20, 24, 31), 2f))
                {
                    g.FillEllipse(brush, 2, 2, 28, 28);
                    g.DrawEllipse(border, 2, 2, 28, 28);
                }

                using (var font = new Font("Segoe UI", 15f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (var sf = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center })
                using (var textBrush = new SolidBrush(Color.White))
                {
                    g.DrawString("D", font, textBrush, new RectangleF(0, 1, 32, 31), sf);
                }

                IntPtr hIcon = bmp.GetHicon();
                Icon newIcon = Icon.FromHandle(hIcon);
                Icon oldIcon = _currentIcon;
                _currentIcon = (Icon)newIcon.Clone();
                _trayIcon.Icon = _currentIcon;

                newIcon.Dispose();
                NativeMethods.DestroyIcon(hIcon);
                if (oldIcon != null) oldIcon.Dispose();
            }
        }
    }

    static class Program
    {
        [STAThread]
        static void Main(string[] args)
        {
            bool createdNew;
            using (var mutex = new Mutex(true, "Global\\DPIbloxTraySingleInstance", out createdNew))
            {
                if (!createdNew)
                {
                    return;
                }

                Application.EnableVisualStyles();
                Application.SetCompatibleTextRenderingDefault(false);
                bool noAutostart = args.Any(a => a.Equals("--no-autostart", StringComparison.OrdinalIgnoreCase));
                Application.Run(new TrayApp(noAutostart));
            }
        }
    }
}

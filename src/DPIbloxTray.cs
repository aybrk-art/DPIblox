using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.NetworkInformation;
using System.Net.Sockets;
using System.Runtime.InteropServices;
using System.Security.Principal;
using System.ServiceProcess;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;
using Microsoft.Win32;

namespace DPIbloxTray
{
    static class NativeMethods
    {
        [DllImport("user32.dll", CharSet = CharSet.Auto)]
        public static extern bool DestroyIcon(IntPtr handle);

        [DllImport("wininet.dll", SetLastError = true)]
        public static extern bool InternetSetOption(IntPtr hInternet, int dwOption, IntPtr lpBuffer, int dwBufferLength);

        public const int INTERNET_OPTION_SETTINGS_CHANGED = 39;
        public const int INTERNET_OPTION_REFRESH = 37;
    }

    sealed class PacServer : IDisposable
    {
        private readonly int _port;
        private readonly int _proxyPort;
        private readonly string _sitesFile;
        private TcpListener _listener;
        private volatile bool _running;
        private string _pacBody = "function FindProxyForURL(url, host) { return \"DIRECT\"; }";
        private List<string> _domains = new List<string>();
        private readonly object _lock = new object();

        public int DomainCount { get { lock (_lock) { return _domains.Count; } } }
        public bool IsRunning { get { return _running; } }

        public PacServer(int port, int proxyPort, string sitesFile)
        {
            _port = port;
            _proxyPort = proxyPort;
            _sitesFile = sitesFile;
            ReloadSites();
        }

        public void ReloadSites()
        {
            var list = new List<string>();
            try
            {
                if (File.Exists(_sitesFile))
                {
                    foreach (var raw in File.ReadAllLines(_sitesFile, Encoding.UTF8))
                    {
                        var line = raw.Trim();
                        if (string.IsNullOrEmpty(line) || line.StartsWith("#") || line.StartsWith("//"))
                            continue;
                        line = line.ToLowerInvariant();
                        if (line.StartsWith("http://")) line = line.Substring(7);
                        if (line.StartsWith("https://")) line = line.Substring(8);
                        int slash = line.IndexOf('/');
                        if (slash >= 0) line = line.Substring(0, slash);
                        line = line.Trim().TrimStart('*', '.');
                        if (!string.IsNullOrEmpty(line) && !list.Contains(line))
                            list.Add(line);
                    }
                }
            }
            catch { }

            if (list.Count == 0)
            {
                list.AddRange(new[] { "gofile.io", "roblox.com", "rbxcdn.com", "robloxlabs.com", "discord.com", "discordapp.com", "discordapp.net", "discord.gg" });
            }

            var sb = new StringBuilder();
            sb.AppendLine("function FindProxyForURL(url, host) {");
            sb.AppendLine("  var h = (host || \"\").toLowerCase();");
            sb.Append("  var domains = [");
            for (int i = 0; i < list.Count; i++)
            {
                if (i > 0) sb.Append(", ");
                sb.Append('"').Append(list[i].Replace("\\", "").Replace("\"", "")).Append('"');
            }
            sb.AppendLine("];");
            sb.AppendLine("  for (var i = 0; i < domains.length; i++) {");
            sb.AppendLine("    var d = domains[i];");
            sb.AppendLine("    if (h === d || dnsDomainIs(h, \".\" + d)) {");
            sb.AppendLine("      return \"PROXY 127.0.0.1:" + _proxyPort + "; DIRECT\";");
            sb.AppendLine("    }");
            sb.AppendLine("  }");
            sb.AppendLine("  return \"DIRECT\";");
            sb.AppendLine("}");

            lock (_lock)
            {
                _domains = list;
                _pacBody = sb.ToString();
            }
        }

        public void Start()
        {
            if (_running) return;
            try
            {
                _listener = new TcpListener(IPAddress.Loopback, _port);
                _listener.Start();
                _running = true;
                Task.Run((Action)AcceptLoop);
            }
            catch
            {
                _running = false;
            }
        }

        private void AcceptLoop()
        {
            while (_running)
            {
                try
                {
                    var client = _listener.AcceptTcpClient();
                    Task.Run(() => HandleClient(client));
                }
                catch
                {
                    if (!_running) break;
                    Thread.Sleep(100);
                }
            }
        }

        private void HandleClient(TcpClient client)
        {
            using (client)
            {
                try
                {
                    client.ReceiveTimeout = 2000;
                    client.SendTimeout = 2000;
                    using (var stream = client.GetStream())
                    {
                        var buf = new byte[1024];
                        int read = 0;
                        try { read = stream.Read(buf, 0, buf.Length); } catch { }
                        if (read <= 0) return;

                        string body;
                        lock (_lock) { body = _pacBody; }
                        byte[] bodyBytes = Encoding.UTF8.GetBytes(body);

                        string header =
                            "HTTP/1.1 200 OK\r\n" +
                            "Content-Type: application/x-ns-proxy-autoconfig; charset=utf-8\r\n" +
                            "Cache-Control: no-cache, no-store, must-revalidate\r\n" +
                            "Pragma: no-cache\r\n" +
                            "Expires: 0\r\n" +
                            "Content-Length: " + bodyBytes.Length + "\r\n" +
                            "Connection: close\r\n\r\n";

                        byte[] headerBytes = Encoding.ASCII.GetBytes(header);
                        stream.Write(headerBytes, 0, headerBytes.Length);
                        stream.Write(bodyBytes, 0, bodyBytes.Length);
                        stream.Flush();
                    }
                }
                catch { }
            }
        }

        public void Stop()
        {
            _running = false;
            try { if (_listener != null) _listener.Stop(); } catch { }
            _listener = null;
        }

        public void Dispose()
        {
            Stop();
        }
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
        private readonly string _sitesFile;

        private readonly PacServer _pacServer;
        private FileSystemWatcher _sitesWatcher;

        private readonly NotifyIcon _trayIcon;
        private readonly ContextMenuStrip _menu;
        private readonly ToolStripMenuItem _miHeader;
        private readonly ToolStripMenuItem _miToggle;
        private readonly ToolStripMenuItem _miBrowserPac;
        private readonly ToolStripMenuItem _miEditSites;
        private readonly ToolStripMenuItem _miRestart;
        private readonly ToolStripMenuItem _miTest;
        private readonly ToolStripMenuItem _miRetest;
        private readonly ToolStripMenuItem _miAutostart;
        private readonly ToolStripMenuItem _miStatus;
        private readonly ToolStripMenuItem _miOpenFolder;
        private readonly ToolStripMenuItem _miExit;

        private readonly System.Windows.Forms.Timer _watchdogTimer;
        private bool _desiredActive = true;
        private bool _browserPacEnabled = true;
        private bool _busy = false;
        private Icon _currentIcon = null;
        private int _lastIconState = -1; // 0=stopped, 1=partial, 2=active

        private const string ServiceName = "ProxiFyreService";
        private const string TaskTrayName = "DPIblox-Tray";
        private const string RegInternetSettings = @"Software\Microsoft\Windows\CurrentVersion\Internet Settings";
        private const int PortCiadpi = 8848;
        private const int PortSingbox = 8849;
        private const int PortPac = 8850;
        private const string PacUrlPrefix = "http://127.0.0.1:8850/proxy.pac";

        public TrayApp(bool noAutostart)
        {
            _rootDir = AppDomain.CurrentDomain.BaseDirectory.TrimEnd('\\');
            _byedpiDir = Path.Combine(_rootDir, "byedpi");
            _scriptsDir = Path.Combine(_rootDir, "scripts");
            _ciadpiExe = Path.Combine(_byedpiDir, "ciadpi.exe");
            _singboxExe = Path.Combine(_byedpiDir, "sing-box.exe");
            _singboxCfg = Path.Combine(_byedpiDir, "sing-box.json");
            _strategyFile = Path.Combine(_byedpiDir, "strategy.txt");
            _sitesFile = Path.Combine(_rootDir, "sites.txt");

            _pacServer = new PacServer(PortPac, PortSingbox, _sitesFile);
            SetupSitesWatcher();

            _menu = new ContextMenuStrip();

            _miHeader = new ToolStripMenuItem("DPIblox v2.1 — Baslatiliyor...") { Enabled = false };
            _miToggle = new ToolStripMenuItem("Korumayi Durdur", null, OnToggleClick);
            _miBrowserPac = new ToolStripMenuItem("Tarayici Destegi (Gofile + Roblox Web)", null, OnBrowserPacToggleClick) { Checked = true };
            _miEditSites = new ToolStripMenuItem("Tarayici Site Listesini Duzenle (sites.txt)", null, OnEditSitesClick);
            _miRestart = new ToolStripMenuItem("Tuneli Yeniden Baslat", null, OnRestartClick);
            _miTest = new ToolStripMenuItem("Baglanti Testi (Discord + Roblox + Gofile)", null, OnTestClick);
            _miRetest = new ToolStripMenuItem("Stratejiyi Yeniden Bul", null, OnRetestClick);
            _miStatus = new ToolStripMenuItem("Durum ve RAM Bilgisi", null, OnStatusClick);
            _miAutostart = new ToolStripMenuItem("Windows Acilisinda Baslat", null, OnAutostartClick);
            _miOpenFolder = new ToolStripMenuItem("Klasoru Ac", null, OnOpenFolderClick);
            _miExit = new ToolStripMenuItem("Cikis (Arka Plani Kapat)", null, OnExitClick);

            _menu.Items.Add(_miHeader);
            _menu.Items.Add(new ToolStripSeparator());
            _menu.Items.Add(_miToggle);
            _menu.Items.Add(_miBrowserPac);
            _menu.Items.Add(_miEditSites);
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

        private void SetupSitesWatcher()
        {
            try
            {
                _sitesWatcher = new FileSystemWatcher(_rootDir, "sites.txt")
                {
                    NotifyFilter = NotifyFilters.LastWrite | NotifyFilters.Size | NotifyFilters.CreationTime | NotifyFilters.FileName,
                    EnableRaisingEvents = true
                };
                FileSystemEventHandler handler = (s, e) =>
                {
                    Thread.Sleep(250);
                    _pacServer.ReloadSites();
                    if (_desiredActive && _browserPacEnabled)
                    {
                        EnableWindowsPac();
                        ShowBalloon("DPIblox Site Listesi", "sites.txt yenilendi (" + _pacServer.DomainCount + " alan adi aktif).", ToolTipIcon.Info);
                    }
                    RefreshUi();
                };
                _sitesWatcher.Changed += handler;
                _sitesWatcher.Created += handler;
            }
            catch { }
        }

        private static void NotifyProxySettingsChanged()
        {
            try
            {
                NativeMethods.InternetSetOption(IntPtr.Zero, NativeMethods.INTERNET_OPTION_SETTINGS_CHANGED, IntPtr.Zero, 0);
                NativeMethods.InternetSetOption(IntPtr.Zero, NativeMethods.INTERNET_OPTION_REFRESH, IntPtr.Zero, 0);
            }
            catch { }
        }

        private void EnableWindowsPac()
        {
            try
            {
                _pacServer.ReloadSites();
                _pacServer.Start();
                using (var key = Registry.CurrentUser.OpenSubKey(RegInternetSettings, true))
                {
                    if (key != null)
                    {
                        string ver = DateTime.UtcNow.Ticks.ToString();
                        key.SetValue("AutoConfigURL", PacUrlPrefix + "?v=" + ver, RegistryValueKind.String);
                    }
                }
                NotifyProxySettingsChanged();
            }
            catch { }
        }

        private void DisableWindowsPac()
        {
            try
            {
                using (var key = Registry.CurrentUser.OpenSubKey(RegInternetSettings, true))
                {
                    if (key != null)
                    {
                        var cur = key.GetValue("AutoConfigURL") as string;
                        if (!string.IsNullOrEmpty(cur) && cur.StartsWith(PacUrlPrefix, StringComparison.OrdinalIgnoreCase))
                        {
                            key.DeleteValue("AutoConfigURL", false);
                        }
                    }
                }
                NotifyProxySettingsChanged();
            }
            catch { }
            _pacServer.Stop();
        }

        private static bool IsWindowsPacConfigured()
        {
            try
            {
                using (var key = Registry.CurrentUser.OpenSubKey(RegInternetSettings, false))
                {
                    if (key == null) return false;
                    var cur = key.GetValue("AutoConfigURL") as string;
                    return !string.IsNullOrEmpty(cur) && cur.StartsWith(PacUrlPrefix, StringComparison.OrdinalIgnoreCase);
                }
            }
            catch { return false; }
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

                // 4. Enable local PAC server for browser sites (Gofile + Roblox Web + Discord Web)
                if (_browserPacEnabled)
                {
                    EnableWindowsPac();
                }

                if (showBalloon)
                {
                    bool ok = IsPortListening(PortCiadpi) && IsPortListening(PortSingbox) && GetServiceStatus() == ServiceControllerStatus.Running;
                    ShowBalloon(
                        "DPIblox",
                        ok ? "Aktif! Discord, Roblox, Studio ve Tarayici (Gofile/Roblox) hazir." : "Baslatildi ancak bazi bilesenler eksik olabilir (Durum'u kontrol edin).",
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
                DisableWindowsPac();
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
                    if (_browserPacEnabled && (!_pacServer.IsRunning || !IsWindowsPacConfigured()))
                    {
                        EnableWindowsPac();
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

        private void OnBrowserPacToggleClick(object sender, EventArgs e)
        {
            _browserPacEnabled = !_browserPacEnabled;
            if (_browserPacEnabled && _desiredActive)
            {
                EnableWindowsPac();
                ShowBalloon("DPIblox Tarayici Destegi", "Acik! Gofile, Roblox ve Discord siteleri tarayicilarda (Opera/Chrome/Edge) otomatik acilir.", ToolTipIcon.Info);
            }
            else
            {
                DisableWindowsPac();
                ShowBalloon("DPIblox Tarayici Destegi", "Kapali. Tarayicilar tamamen dogrudan internete baglanir.", ToolTipIcon.Info);
            }
            RefreshUi();
        }

        private void OnEditSitesClick(object sender, EventArgs e)
        {
            try
            {
                if (!File.Exists(_sitesFile))
                {
                    File.WriteAllText(_sitesFile,
                        "# Her satira bir alan adi yazin (alt alan adlari otomatik dahil olur).\r\n" +
                        "gofile.io\r\nroblox.com\r\nrbxcdn.com\r\nrobloxlabs.com\r\nrblx.co\r\nrbx.com\r\ndiscord.com\r\ndiscordapp.com\r\ndiscordapp.net\r\ndiscord.gg\r\ndiscord.media\r\n",
                        Encoding.UTF8);
                }
                Process.Start("notepad.exe", "\"" + _sitesFile + "\"");
            }
            catch { }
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
                ShowBalloon("DPIblox", "Discord, Roblox ve Gofile baglantisi test ediliyor...", ToolTipIcon.Info);
                string dUpd = TestUrl("https://updates.discord.com/distributions/app/manifests/latest?channel=stable&platform=win&arch=x64");
                string dApi = TestUrl("https://discord.com/api/v9/experiments");
                string rWeb = TestUrl("https://www.roblox.com/");
                string gWeb = TestUrl("https://gofile.io/");

                string summary =
                    "Discord Update : " + dUpd + "\n" +
                    "Discord API    : " + dApi + "\n" +
                    "Roblox Web     : " + rWeb + "\n" +
                    "Gofile         : " + gWeb;

                bool allOk = dUpd.StartsWith("OK") && dApi.StartsWith("OK") && rWeb.StartsWith("OK") && gWeb.StartsWith("OK");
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
                    Arguments = "-I -sS -x http://127.0.0.1:8849 --connect-timeout 4 --max-time 6 \"" + url + "\"",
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
                    string lastHttp = (outStr ?? "")
                        .Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries)
                        .Where(l => l.StartsWith("HTTP/"))
                        .LastOrDefault() ?? "";
                    if (!string.IsNullOrEmpty(lastHttp))
                        return "OK (" + lastHttp.Trim() + ")";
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
            bool pacOk = _pacServer.IsRunning && IsWindowsPacConfigured();
            var svcStatus = GetServiceStatus();
            string strat = ReadStrategy();

            double ramCiadpi = GetProcessRamMb("ciadpi");
            double ramSingbox = GetProcessRamMb("sing-box");
            double ramProxiFyre = GetProcessRamMb("ProxiFyre");
            double ramTray = Math.Round(Process.GetCurrentProcess().WorkingSet64 / (1024.0 * 1024.0), 1);
            double totalRam = Math.Round(ramCiadpi + ramSingbox + ramProxiFyre + ramTray, 1);

            string info =
                "DPIblox v2.1 — Birlesik Sistem (Discord + Roblox + Studio + Gofile)\n" +
                "------------------------------------------------------------------\n" +
                "ByeDPI (Port 8848)      : " + (p8848 ? "Calisiyor" : "Kapali") + " (" + ramCiadpi.ToString("0.0") + " MB)\n" +
                "sing-box (Port 8849)    : " + (p8849 ? "Calisiyor" : "Kapali") + " (" + ramSingbox.ToString("0.0") + " MB)\n" +
                "ProxiFyreService        : " + (svcStatus.HasValue ? svcStatus.Value.ToString() : "Kurulu Degil") + " (" + ramProxiFyre.ToString("0.0") + " MB)\n" +
                "Tarayici PAC (Port 8850): " + (pacOk ? ("Aktif (" + _pacServer.DomainCount + " site)") : "Kapali") + "\n" +
                "DPIblox Tepsi (Tray)    : Calisiyor (" + ramTray.ToString("0.0") + " MB)\n" +
                "------------------------------------------------------------------\n" +
                "Toplam RAM Kullanimi    : ~" + totalRam.ToString("0.0") + " MB\n" +
                "Aktif Strateji          : " + strat + "\n" +
                "Otomatik Baslatma       : " + (IsAutostartEnabled() ? "Acik" : "Kapali") + "\n" +
                "Yonetici Yetkisi        : " + (IsAdministrator() ? "Evet (UAC'siz kontrol)" : "Hayir") + "\n\n" +
                "Diger oyunlar ve siteler: 0 ms etki (Sadece whitelist)";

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
            try { if (_sitesWatcher != null) _sitesWatcher.Dispose(); } catch { }
            StopAll(false);
            _pacServer.Dispose();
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
                statusText = "Aktif (Discord + Roblox + Gofile)";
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
            _miHeader.Text = "DPIblox v2.1 — " + statusText;
            _miToggle.Text = _desiredActive ? "Korumayi Durdur" : "Korumayi Baslat";
            _miBrowserPac.Checked = _browserPacEnabled && _pacServer.IsRunning && IsWindowsPacConfigured();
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

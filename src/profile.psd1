# CS-FPS-OS profile: everything the script may change, as data.
# Rules (tests/Static.Tests.ps1 enforces them):
#   * Never touch anything in Protected: FACEIT / Steam / boot / logon / audio / network / update / VBS.
#   * No bcdedit, no hypervisor, no Secure Boot / TPM / HVCI / DEP / mitigation changes. FACEIT checks most of them.
# Four sets:
#   * The top level is what every run applies.
#   * Extended is added only by -Extended: reversible, but it costs a feature or some isolation, or nobody has
#     shown that it helps. It also holds the apps whose removal can take your data with it.
#   * Max is added only by -Max: printing, virtual machines, the Search window and the UAC prompt off, whatever the hardware.
#   * Retired is what older versions changed and this one does not. Apply ignores it, Restore still accepts it.
#     NEVER just delete an entry from a list: move it to Retired, or people who applied it cannot undo it.
@{
    # Written into audit reports.
    Version = '1.6.0'

    # Last day of security updates per Windows 11 build (Audit warns after it). Source:
    # https://learn.microsoft.com/windows/release-health/supported-versions-windows-client
    # HomePro: Home, Pro, Pro Education, Pro for Workstations. Enterprise: Enterprise, Education, IoT Enterprise.
    WindowsSupport = @(
        @{ Build = 22000; Version = '21H2'; HomePro = '2023-10-10'; Enterprise = '2024-10-08' }
        @{ Build = 22621; Version = '22H2'; HomePro = '2024-10-08'; Enterprise = '2025-10-14' }
        @{ Build = 22631; Version = '23H2'; HomePro = '2025-11-11'; Enterprise = '2026-11-10' }
        @{ Build = 26100; Version = '24H2'; HomePro = '2026-10-13'; Enterprise = '2027-10-12' }
        @{ Build = 26200; Version = '25H2'; HomePro = '2027-10-12'; Enterprise = '2028-10-10' }
        @{ Build = 28000; Version = '26H1'; HomePro = '2028-03-14'; Enterprise = '2029-03-13' }
        @{ Build = 26300; Version = '26H2'; HomePro = '2028-10-10'; Enterprise = '2029-10-09' }
    )

    # Services that must keep their default start type. Disabling any of these breaks
    # FACEIT AC, Steam/VAC, boot, logon, audio, network, Windows Update or Core Isolation.
    Protected = @(
        'FACEIT', 'FACEITService', 'Steam Client Service',
        'RpcSs', 'RpcEptMapper', 'DcomLaunch', 'BrokerInfrastructure', 'LSM', 'SamSs', 'ProfSvc',
        'UserManager', 'StateRepository', 'CoreMessagingRegistrar', 'PlugPlay', 'Power', 'EventLog',
        'EventSystem', 'SENS', 'SystemEventsBroker', 'TimeBrokerSvc', 'Schedule', 'Winmgmt',
        'Appinfo', 'AppXSvc', 'ClipSVC', 'AppReadiness', 'AppIDSvc', 'CryptSvc', 'KeyIso',
        'Dhcp', 'Dnscache', 'nsi', 'NlaSvc', 'netprofm', 'Wcmsvc', 'BFE', 'mpssvc',
        'LanmanWorkstation', 'WinHttpAutoProxySvc', 'Audiosrv', 'AudioEndpointBuilder', 'MMCSS',
        'TextInputManagementService', 'TabletInputService', 'camsvc', 'CaptureService',
        'DispBrokerDesktopSvc', 'DisplayEnhancementService', 'FontCache', 'DeviceInstall', 'DsmSvc',
        'DevQueryBroker', 'hidserv', 'gpsvc', 'msiserver', 'TrustedInstaller', 'wuauserv', 'UsoSvc',
        'WaaSMedicSvc', 'BITS', 'uhssvc', 'W32Time', 'TBS', 'SecurityHealthService', 'wscsvc',
        'WinDefend', 'WdNisSvc', 'Sense', 'MDCoreSvc', 'SgrmBroker', 'HvHost', 'vmcompute',
        'AarSvc', 'CredentialEnrollmentManagerUserSvc', 'UdkUserSvc', 'WpnService', 'WpnUserService',
        'TokenBroker', 'wlidsvc', 'NgcSvc', 'NgcCtnrSvc', 'WbioSrvc', 'Themes', 'DoSvc',
        'InstallService', 'VaultSvc', 'StorSvc', 'webthreatdefsvc', 'webthreatdefusersvc',
        # PPPoE / dial-up internet (common for DSL/fibre worldwide) needs the RAS + telephony chain
        'RasMan', 'RasAuto', 'SstpSvc', 'TapiSrv',
        # Taskbar calendar flyout, Start and Settings read user data through these
        'UnistoreSvc', 'UserDataSvc'
    )

    # Disabled (Start = 4). Missing services are skipped. Most of these are start-on-demand and not running
    # anyway: they save little, they just cannot be started any more.
    Services = @(
        # Telemetry / compatibility / store demo / Insider
        'DiagTrack', 'dmwappushservice', 'PcaSvc', 'TroubleshootingSvc', 'RetailDemo', 'wisvc', 'WSAIFabricSvc',
        # Xbox network services (CS2 does not use them)
        'XblAuthManager', 'XblGameSave', 'XboxNetApiSvc',
        # Remote access / sharing / legacy network: a smaller attack surface, not FPS
        'RemoteRegistry', 'SessionEnv', 'TermService', 'UmRdpService',
        'WinRM', 'RpcLocator', 'SharedAccess', 'iphlpsvc', 'lmhosts', 'LanmanServer',
        'WebClient', 'FDResPub', 'SSDPSRV', 'upnphost', 'lltdsvc',
        'PeerDistSvc', 'p2psvc', 'p2pimsvc', 'PNRPsvc', 'PNRPAutoReg', 'NcdAutoSetup', 'NcaSvc',
        'CscService', 'workfolderssvc', 'TrkWks', 'MSiSCSI', 'SNMPTrap', 'ALG', 'icssvc', 'WMPNetworkSvc',
        # Maps / location / phone / wallet
        'MapsBroker', 'lfsvc', 'PhoneSvc', 'SmsRouter', 'WalletService', 'SEMgrSvc',
        # Business deployment and other services a gaming PC does not use
        'AxInstSV', 'AppMgmt', 'EntAppSvc', 'autotimesvc', 'NaturalAuthentication', 'PushToInstall'
    )

    # Per-user service templates: Start = 4 and UserServiceFlags = 0 stop the per-logon copy
    # (<name>_xxxxx) from being created at all.
    UserServices = @('OneSyncSvc', 'PimIndexMaintenanceSvc', 'MessagingService')

    # Hardware-dependent groups. Each one is disabled only when its Detect test says the PC
    # does not need it. If a test cannot run, the group is kept. -KeepPrinter / -KeepBluetooth / -KeepWifi
    # force a group on.
    #   Printer    a real (non-PDF/XPS) printer is installed
    #   Bluetooth  the PC has a Bluetooth radio (a dongle must be plugged in)
    #   Wifi       the PC has a wireless adapter, or it is a laptop
    #   Laptop     a battery exists (sensors drive auto-brightness / rotation)
    #   Touch      a touch screen or pen digitizer exists
    #   DualCcdX3D a Ryzen 9 X3D whose V-Cache sits on one of two dies: Windows needs Game Bar to pick the right one
    #   Hdd        Windows is on a spinning disk (SysMain prefetch helps there)
    #   Domain     the PC is joined to a work/school domain
    Groups = @(
        @{ Name = 'Printing';        Detect = 'Printer';    Services = @('Spooler', 'PrintNotify', 'Fax', 'fdPHost'); UserServices = @('PrintWorkflowUserSvc') }
        @{ Name = 'Bluetooth';       Detect = 'Bluetooth';  Services = @('bthserv', 'BTAGService', 'BthAvctpSvc'); UserServices = @('BluetoothUserService', 'DeviceAssociationBrokerSvc') }
        @{ Name = 'Wi-Fi / WWAN';    Detect = 'Wifi';       Services = @('WlanSvc', 'WwanSvc', 'wlpasvc', 'WFDSConMgrSvc', 'wcncsvc'); UserServices = @() }
        @{ Name = 'Laptop sensors';  Detect = 'Laptop';     Services = @('SensorService', 'SensrSvc', 'SensorDataService'); UserServices = @() }
        @{ Name = 'Touch / pen';     Detect = 'Touch';      Services = @(); UserServices = @('PenService') }
        @{ Name = 'Game Bar recording'; Detect = 'DualCcdX3D'; Services = @(); UserServices = @('BcastDVRUserService') }
        @{ Name = 'Domain logon';    Detect = 'Domain';     Services = @('Netlogon'); UserServices = @() }
    )

    # Network adapter advanced properties, by standard / vendor registry keyword, so they work
    # whatever the driver language. A keyword is set only if the adapter has it and accepts the value.
    NicProperties = @{
        # Energy saving that can drop the link (Intel suggests EEE off as a mitigation for the I225-V) or add wake-up time
        '*EEE' = '0'; 'EEE' = '0'; 'AdvancedEEE' = '0'; 'EEELinkAdvertisement' = '0'; 'EnableGreenEthernet' = '0'
        'GigaLite' = '0'; 'PowerSavingMode' = '0'; 'AutoDisableGigabit' = '0'; 'ULPMode' = '0'
        'SipsEnabled' = '0'; 'ReduceSpeedOnPowerDown' = '0'; '*SelectiveSuspend' = '0'
        # Spread receive work over cores (the Windows default)
        '*RSS' = '1'
    }
    # Protocol bindings turned off on physical adapters: link-layer discovery and SMB server.
    NicBindings = @('ms_lltdio', 'ms_rspndr', 'ms_lldp', 'ms_server')
    # Extended only. DSCP 46 (Expedited Forwarding) on cs2.exe traffic. It helps only where your own router
    # prioritises it. Default Wi-Fi mapping puts 46 in the Video queue, not Voice (RFC 8325).
    QosDscp = 46

    # GPU settings, all opt-in. Option: the switch that asks for it. Needs / Active: Get-CsGpuState
    # properties that must be true before it is set, and that say it is already on.
    # HAGS: 2 = on, 1 = off, missing = Windows decides.
    Gpu = @{
        Settings = @(
            @{ Label = 'Hardware-accelerated GPU scheduling'; Option = 'Hags'; Needs = 'HagsSupported'; Active = 'HagsEnabled'; Reboot = $true
               Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; Name = 'HwSchMode'; Kind = 'DWord'; Value = 2 }
        )
    }

    Tasks = @(
        '\Microsoft\Windows\Application Experience\StartupAppTask'
        '\Microsoft\Windows\Application Experience\PcaPatchDbTask'
        '\Microsoft\Windows\Autochk\Proxy'
        '\Microsoft\Windows\Customer Experience Improvement Program\Consolidator'
        '\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip'
        '\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector'
        '\Microsoft\Windows\Feedback\Siuf\DmClient'
        '\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload'
        '\Microsoft\Windows\Power Efficiency Diagnostics\AnalyzeSystem'
        '\Microsoft\Windows\Maps\MapsUpdateTask'
        '\Microsoft\Windows\Maps\MapsToastTask'
        '\Microsoft\XblGameSave\XblGameSaveTask'
    )
    # Wildcard task names under the root folder.
    TaskPatterns = @()

    # Removed for all users and from the image (new users do not get them back).
    # Not restorable by -Restore; reinstall from Microsoft Store if needed. Apps that can hold your own
    # data, or that people do use, are in Extended.
    Appx = @(
        'Microsoft.BingNews', 'Microsoft.BingSearch', 'Microsoft.BingWeather', 'Microsoft.BingFinance', 'Microsoft.BingSports',
        'Microsoft.Copilot', 'Microsoft.Windows.Copilot', 'Microsoft.Windows.Ai.Copilot.Provider',
        'Microsoft.GamingApp', 'Microsoft.XboxApp', 'Microsoft.Getstarted',
        'Microsoft.Microsoft3DViewer', 'Microsoft.MicrosoftOfficeHub', 'Microsoft.MicrosoftSolitaireCollection',
        'Microsoft.MixedReality.Portal', 'Microsoft.People', 'Microsoft.SkypeApp',
        'Microsoft.StartExperiencesApp', 'Microsoft.Wallet', 'Microsoft.Windows.DevHome',
        'Microsoft.WindowsFeedbackHub', 'Microsoft.WindowsMaps', 'Microsoft.ZuneVideo',
        'MicrosoftCorporationII.QuickAssist', 'MSTeams', 'MicrosoftTeams', 'Microsoft.549981C3F5F10',
        'MicrosoftWindows.Client.WebExperience', 'Microsoft.News', 'Microsoft.Messaging', 'Microsoft.OneConnect', 'Microsoft.Print3D',
        'Microsoft.WidgetsPlatformRuntime', 'Microsoft.Windows.AIHub', 'Microsoft.3DBuilder', 'Microsoft.NetworkSpeedTest', 'Microsoft.Office.Sway',
        'Microsoft.BingTranslator', 'Microsoft.BingTravel', 'Microsoft.BingFoodAndDrink', 'Microsoft.BingHealthAndFitness'
    )
    # Never removed, even if a pattern above would match them.
    AppxKeep = @(
        'Microsoft.VCLibs*', 'Microsoft.UI.Xaml*', 'Microsoft.NET.*', 'Microsoft.WindowsAppRuntime*',
        'Microsoft.DesktopAppInstaller', 'Microsoft.WindowsStore', 'Microsoft.StorePurchaseApp',
        'Microsoft.SecHealthUI', 'windows.immersivecontrolpanel', 'Microsoft.Windows.ShellExperienceHost',
        'Microsoft.Windows.StartMenuExperienceHost', 'MicrosoftWindows.Client.CBS', 'MicrosoftWindows.Client.Core',
        'Microsoft.AAD.BrokerPlugin', 'Microsoft.AccountsControl', 'Microsoft.LockApp', '*Extension',
        'NVIDIACorp.*', 'AdvancedMicroDevicesInc*', 'RealtekSemiconductorCorp.*'
    )

    # Startup entries (Run keys and Startup folders) that stay enabled: game / voice / drivers / peripherals, security and VPN
    # software, password managers, OEM fan and power tools, touchpads, streaming tools. Everything else is switched off the same
    # way Task Manager does it (StartupApproved), so it is reversible.
    StartupKeep = 'steam|faceit|discord|teamspeak|ts3|mumble|nvidia|nvcontainer|amd|radeon|intel|igfx|realtek|rtk|audio|nahimic|sonic|voicemeeter|wave|poly|plantronics|jabra|sennheiser|epos|beyerdynamic|audeze|astro|turtle|creative|fiio|logi|lghub|razer|steelseries|zowie|hyperx|wooting|corsair|icue|glorious|pulsar|vaxee|lamzu|endgame|finalmouse|synaptics|syntp|elan|etd|ctfmon|armoury|asus|rog|msi|dragon|gigabyte|aorus|lenovo|vantage|legion|dell|alienware|omen|acer|predator|nitrosense|clevo|controlcenter|defender|securityhealth|bitdefender|kaspersky|avast|avg|eset|egui|norton|malwarebytes|mcafee|sophos|webroot|trend|avira|f-secure|panda|comodo|nordvpn|protonvpn|windscribe|mullvad|expressvpn|surfshark|wireguard|openvpn|tailscale|bitwarden|1password|keepass|dashlane|lastpass|yubi|obs|streamlabs|elgato|streamdeck|nvbroadcast|broadcast|360safe|360tray|huorong|hipstray|qqpctray|g data|drweb|spideragent|zonealarm|totalav|k7|emsisoft|ahnlab|quick heal|cloudflare|private internet access|pia-client|cyberghost|cisco|forti|globalprotect|zerotier|hamachi|adguard|nzxt|fancontrol|fan control|l-connect|roccat|signalrgb|voicemod|dolby|dts'

    # scripts\Background.ps1 lists the software of other companies that starts with Windows and switches off what the user picks.
    # These stay whatever the user picks. Match is tested at the start of a word in the name, description and path.
    BackgroundKeep = @(
        @{ Why = 'anti-cheat'; Match = 'faceit|steam client service|easyanticheat|easy anti-cheat|eaanticheat|battleye|beservice|vgc\b|vgk\b|vanguard' }
        @{ Why = 'driver, sound or cooling'; Match = 'nvidia|nvdisplay|nvcontainer|amd|radeon|realtek|rtk|igfx|igcc|intel\(r\) graphics|audio|nahimic|sonic studio|dolby|dts|synaptics|elan|thunderbolt|nzxt|fancontrol|fan control|l-connect' }
        @{ Why = 'security or VPN'; Match = 'defender|securityhealth|bitdefender|kaspersky|avast|avg|eset|norton|malwarebytes|mcafee|sophos|webroot|trend micro|avira|f-secure|panda security|comodo|360safe|huorong|g data|drweb|zonealarm|totalav|emsisoft|ahnlab|nordvpn|protonvpn|proton vpn|windscribe|mullvad|expressvpn|surfshark|wireguard|openvpn|tailscale|cloudflare|cisco|forti|globalprotect|zerotier' }
        @{ Why = 'security updates'; Match = 'edgeupdate|google ?updat|gupdate|mozilla ?maintenance|brave ?(?:elevation|update)|clicktorun' }
    )

    # Registry values. HKCU applies to the account that runs the script.
    Registry = @(
        # OnlyIf: change the value only when it is missing or one of these. Anything else is somebody's choice.
        # KeepOnX3D: left alone on a dual-CCD X3D CPU, because Windows finds the game through these parts.

        # --- Telemetry / ads / suggestions ---
        # 1 = required data only, the lowest level Home and Pro honour (0 works on Enterprise/Education/Server only)
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'AllowTelemetry'; Kind = 'DWord'; Value = 1; OnlyIf = @(1, 2, 3) }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'DoNotShowFeedbackNotifications'; Kind = 'DWord'; Value = 1 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo'; Name = 'DisabledByGroupPolicy'; Kind = 'DWord'; Value = 1 }
        # The three CloudContent policies act on Enterprise/Education only; the ContentDeliveryManager values below do the work elsewhere
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableWindowsConsumerFeatures'; Kind = 'DWord'; Value = 1 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableCloudOptimizedContent'; Kind = 'DWord'; Value = 1 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableConsumerAccountStateContent'; Kind = 'DWord'; Value = 1 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'PublishUserActivities'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'EnableActivityFeed'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\PushToInstall'; Name = 'DisablePushToInstall'; Kind = 'DWord'; Value = 1 }
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo'; Name = 'Enabled'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy'; Name = 'TailoredExperiencesWithDiagnosticDataEnabled'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKCU:\Software\Microsoft\Input\TIPC'; Name = 'Enabled'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKCU:\Software\Microsoft\InputPersonalization'; Name = 'RestrictImplicitInkCollection'; Kind = 'DWord'; Value = 1 }
        @{ Path = 'HKCU:\Software\Microsoft\InputPersonalization'; Name = 'RestrictImplicitTextCollection'; Kind = 'DWord'; Value = 1 }
        @{ Path = 'HKCU:\Software\Microsoft\Siuf\Rules'; Name = 'NumberOfSIUFInPeriod'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Start_TrackProgs'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Start_IrisRecommendations'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SilentInstalledAppsEnabled'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SystemPaneSuggestionsEnabled'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SoftLandingEnabled'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-338388Enabled'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-338389Enabled'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-353694Enabled'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-353696Enabled'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'OemPreInstalledAppsEnabled'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'PreInstalledAppsEnabled'; Kind = 'DWord'; Value = 0 }

        # --- Search, Widgets, Recall ---
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search'; Name = 'SearchboxTaskbarMode'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search'; Name = 'BingSearchEnabled'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKCU:\Software\Policies\Microsoft\Windows\Explorer'; Name = 'DisableSearchBoxSuggestions'; Kind = 'DWord'; Value = 1 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name = 'DisableAIDataAnalysis'; Kind = 'DWord'; Value = 1 }

        # --- Edge in the background ---
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name = 'StartupBoostEnabled'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name = 'BackgroundModeEnabled'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name = 'HubsSidebarEnabled'; Kind = 'DWord'; Value = 0 }

        # --- Windows Update: downloads and installs as usual (FACEIT blocks unpatched PCs), but pushes no drivers ---
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'ExcludeWUDriversInQualityUpdate'; Kind = 'DWord'; Value = 1 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization'; Name = 'DODownloadMode'; Kind = 'DWord'; Value = 0 }

        # --- Game Bar / DVR off, Game Mode on ---
        @{ Path = 'HKCU:\System\GameConfigStore'; Name = 'GameDVR_Enabled'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'; Name = 'AppCaptureEnabled'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR'; Name = 'AllowGameDVR'; Kind = 'DWord'; Value = 0; KeepOnX3D = $true }
        @{ Path = 'HKCU:\Software\Microsoft\GameBar'; Name = 'UseNexusForGameBarEnabled'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKCU:\Software\Microsoft\GameBar'; Name = 'AutoGameModeEnabled'; Kind = 'DWord'; Value = 1 }
        @{ Path = 'HKCU:\Software\Microsoft\GameBar'; Name = 'AllowAutoGameMode'; Kind = 'DWord'; Value = 1 }

        # --- Mouse: no acceleration (CS2 uses raw input; this fixes the desktop/menus) ---
        @{ Path = 'HKCU:\Control Panel\Mouse'; Name = 'MouseSpeed'; Kind = 'String'; Value = '0' }
        @{ Path = 'HKCU:\Control Panel\Mouse'; Name = 'MouseThreshold1'; Kind = 'String'; Value = '0' }
        @{ Path = 'HKCU:\Control Panel\Mouse'; Name = 'MouseThreshold2'; Kind = 'String'; Value = '0' }

        # --- Keyboard: no "turn on Sticky Keys?" window over the game when a key is pressed repeatedly or held.
        #     The defaults minus the hotkey bit (0x4). Never touched if you use or customised the feature ---
        @{ Path = 'HKCU:\Control Panel\Accessibility\StickyKeys'; Name = 'Flags'; Kind = 'String'; Value = '506'; OnlyIf = @('510', '506') }
        @{ Path = 'HKCU:\Control Panel\Accessibility\Keyboard Response'; Name = 'Flags'; Kind = 'String'; Value = '122'; OnlyIf = @('126', '122') }
        @{ Path = 'HKCU:\Control Panel\Accessibility\ToggleKeys'; Name = 'Flags'; Kind = 'String'; Value = '58'; OnlyIf = @('62', '58') }

        # --- Desktop: no animations / transparency (looks only) ---
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name = 'EnableTransparency'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKCU:\Control Panel\Desktop\WindowMetrics'; Name = 'MinAnimate'; Kind = 'String'; Value = '0' }
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarAnimations'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowTaskViewButton'; Kind = 'DWord'; Value = 0 }
    )

    # Active hours, 08:00 to 02:00 (18 hours is the longest Windows allows): no automatic restart in that time.
    # Documented policy, https://learn.microsoft.com/windows/deployment/update/waas-restart
    # Written only when you have not set active hours yourself.
    ActiveHours = @(
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'ActiveHoursStart'; Kind = 'DWord'; Value = 8 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'ActiveHoursEnd'; Kind = 'DWord'; Value = 2 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'SetActiveHours'; Kind = 'DWord'; Value = 1 }
    )

    # ---------------------------------------------------------------- only with -Extended
    Extended = @{
        Services = @(
            'WSearch',                                                # Start menu, Explorer and Outlook search get slow or incomplete
            'WerSvc', 'wercplsupport',                                # no crash reports when CS2 or a driver crashes
            'DPS', 'WdiServiceHost', 'WdiSystemHost',                 # network/audio troubleshooters, boot time record
            'CDPSvc',                                                 # Night light, Phone Link, nearby sharing
            # Telemetry that PC makers install, each in a process of its own. Not their drivers, hotkeys or fan control
            'ESRV_SVC_QUEENCREEK', 'USER_ESRV_SVC_QUEENCREEK', 'SystemUsageReportSvc_QUEENCREEK',   # Intel Computing Improvement Program
            'IntelTelemetryAgent', 'IntelCollectorService',
            'HpTouchpointAnalyticsService',                           # HP
            'DDVDataCollector', 'DDVRulesProcessor', 'DDVCollectorSvcApi',   # Dell Data Vault: SupportAssist loses its history
            'NvTelemetryContainer'                                    # old NVIDIA drivers
        )
        UserServices = @(
            'CDPUserSvc',                                             # with CDPSvc
            'cbdhsvc',                                                # clipboard history (Win+V)
            'NPSMSvc',                                                # "now playing" panel for media keys
            'P9RdrService'                                            # Linux files from WSL in Explorer
        )
        Groups = @(
            @{ Name = 'SysMain (HDD)';         Detect = 'Hdd';       Services = @('SysMain'); UserServices = @() }
            @{ Name = 'Windows health (laptop)'; Detect = 'Laptop';  Services = @('whesvc'); UserServices = @() }
        )
        Tasks = @(
            '\Microsoft\Windows\Windows Error Reporting\QueueReporting'
        )
        TaskPatterns = @('OneDrive*')
        # Microseconds at best, and more CPU time while something downloads.
        NicProperties = @{ '*InterruptModeration' = '0' }
        Registry = @(
            # svchost grouping: on a Windows 11 laptop 87 svchost.exe become about 45 (calculated). Fewer processes, NOT more FPS: services share a process
            # again, so one crash takes several down and they are less isolated from each other.
            @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control'; Name = 'SvcHostSplitThresholdInKB'; Kind = 'DWord'; Value = 0xFFFFFFFF }
            # This PC cannot be linked to a phone
            @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'EnableMmx'; Kind = 'DWord'; Value = 0 }
            # Resume ("continue what you had open on your phone"). CrossDeviceResume.exe may still start on some builds
            @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\CrossDeviceResume\Configuration'; Name = 'IsResumeAllowed'; Kind = 'DWord'; Value = 0 }
            # Windows Error Reporting off
            @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting'; Name = 'Disabled'; Kind = 'DWord'; Value = 1 }
            # OneDrive stops syncing
            @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\OneDrive'; Name = 'DisableFileSyncNGSC'; Kind = 'DWord'; Value = 1 }
            # MMCSS: 10 is the real minimum (lower values count as 20). No effect on CS2 has been measured
            @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'; Name = 'SystemResponsiveness'; Kind = 'DWord'; Value = 10 }
            # Store apps may not run in the background: no notifications or sync from them
            @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Name = 'LetAppsRunInBackground'; Kind = 'DWord'; Value = 2; KeepOnX3D = $true }
            @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications'; Name = 'GlobalUserDisabled'; Kind = 'DWord'; Value = 1; KeepOnX3D = $true }
        )
        # Not restorable. These can hold your own data or are used by many people.
        Appx = @(
            'Clipchamp.Clipchamp', 'Microsoft.GetHelp', 'Microsoft.MicrosoftStickyNotes', 'Microsoft.Office.OneNote',
            'Microsoft.OutlookForWindows', 'microsoft.windowscommunicationsapps', 'Microsoft.PowerAutomateDesktop', 'Microsoft.Todos',
            'Microsoft.WindowsAlarms', 'Microsoft.WindowsCamera', 'Microsoft.WindowsSoundRecorder', 'Microsoft.ZuneMusic',
            'Microsoft.YourPhone', 'MicrosoftWindows.CrossDevice',
            'Microsoft.M365Companions', 'MicrosoftCorporationII.Windows365', 'Microsoft.MicrosoftJournal', 'Microsoft.Whiteboard',
            'Microsoft.PCManager', 'Microsoft.MicrosoftPCManager',
            # Apps from other companies that come with many new PCs
            '7EE7776C.LinkedInforWindows', 'BytedancePte.Ltd.TikTok', 'FACEBOOK.FACEBOOK', 'Facebook.Instagram', 'Facebook.InstagramBeta',
            '4DF9E0F8.Netflix', 'Disney.37853FC22B2CE', 'AmazonVideo.PrimeVideo', 'Amazon.com.Amazon',
            'king.com.CandyCrushSaga', 'king.com.CandyCrushSodaSaga', 'king.com.BubbleWitch3Saga'
        )
        # Not restorable, and never removed on a dual-CCD X3D CPU.
        AppxGameBar = @(
            'Microsoft.XboxGamingOverlay', 'Microsoft.XboxGameOverlay', 'Microsoft.XboxSpeechToTextOverlay',
            'Microsoft.XboxIdentityProvider', 'Microsoft.Xbox.TCUI'
        )
    }

    # ---------------------------------------------------------------- only with -Max, which [1] Apply in the menu uses
    Max = @{
        # Groups that go even when the PC has the hardware. -KeepPrinter still wins.
        Groups = @('Printer')
        # Virtual machines, WSL and containers. HvHost and vmcompute stay in Protected, and the hypervisor itself is not
        # touched: Core Isolation (VBS) runs on it, and FACEIT asks for that.
        Services = @(
            'vmms', 'hns', 'nvagent', 'WSLService', 'LxssManager',
            'vmicguestinterface', 'vmicheartbeat', 'vmickvpexchange', 'vmicrdv', 'vmicshutdown', 'vmictimesync', 'vmicvmsession', 'vmicvss',
            'VMAuthdService', 'VMnetDHCP', 'VMware NAT Service', 'VMUSBArbService',   # VMware
            'VBoxSDS', 'com.docker.service',                                         # VirtualBox, Docker Desktop
            'DusmSvc',                                                               # data usage page and data limits; one svchost.exe of its own
            'ShellHWDetection'                                                       # AutoPlay: nothing opens by itself when a USB drive is plugged in. No FPS
        )
        Registry = @(
            # Policy "Fully disable Search UI": typing in Start, Win+S and the Search button do nothing any more. Apps are opened from
            # the Start menu list. File Explorer has its own search box
            @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Name = 'DisableSearch'; Kind = 'DWord'; Value = 1 }
            # UAC at "Never notify": administrators get no prompt any more, so any program can take administrator rights unasked.
            # No process fewer, no FPS. NEVER add EnableLUA = 0: it removes the split between normal and administrator programs
            @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name = 'ConsentPromptBehaviorAdmin'; Kind = 'DWord'; Value = 0 }
            @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name = 'PromptOnSecureDesktop'; Kind = 'DWord'; Value = 0 }
        )
    }

    # ---------------------------------------------------------------- never applied, still restorable
    Retired = @{
        Services = @(
            # Security updates for Edge and WebView2, which many apps embed
            'edgeupdate', 'edgeupdatem', 'MicrosoftEdgeElevationService',
            # Windows uses it to decide whether the next version can be offered
            'InventorySvc',
            # Your backups, parental controls
            'fhsvc', 'SDRSVC', 'wbengine', 'CloudBackupRestoreSvc', 'WpcMonSvc',
            # Start on demand or disabled by default: nothing gained
            'diagnosticshub.standardcollector.service', 'diagsvc', 'GraphicsPerfSvc', 'Wecsvc', 'AssignedAccessManagerSvc',
            'RemoteAccess', 'ssh-agent', 'NetTcpPortSharing',
            # Gone from current Windows
            'AJRouter', 'spectrum', 'perceptionsimulation', 'MixedRealityOpenXRSvc', 'SharedRealitySvc',
            # Only the versions before 1.1.0 disabled these; now in Protected
            'RasAuto', 'TapiSrv', 'UnistoreSvc', 'UserDataSvc',
            # Up to 1.2.0. All start on demand, so switching them off saved nothing and could break something:
            'dot3svc',                                                # wired networks with a sign-in (802.1X: dorms, campus)
            'IpxlatCfgSvc',                                           # IPv4 on IPv6-only networks
            'ConsentUxUserSvc', 'DevicePickerUserSvc', 'DevicesFlowUserSvc',   # permission prompts, casting: not only Bluetooth
            'stisvc', 'WiaRpc',                                       # scanners and cameras without a printer
            'XboxGipSvc',                                             # controllers that were not plugged in at the time
            'ScDeviceEnum', 'SCardSvr', 'SCPolicySvc', 'CertPropSvc'  # smart cards and e-signature sticks, same reason
        )
        Tasks = @(
            '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser'
            '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser Exp'
            '\Microsoft\Windows\Application Experience\ProgramDataUpdater'
            '\Microsoft\Windows\Application Experience\MareBackup'
            '\Microsoft\Windows\Flighting\OneSettings\RefreshCache'
            '\Microsoft\Windows\Shell\FamilySafetyMonitor'
            '\Microsoft\Windows\Shell\FamilySafetyRefreshTask'
            '\Microsoft\Windows\DiskFootprint\Diagnostics'
            '\Microsoft\Windows\CloudExperienceHost\CreateObjectTask'
            '\Microsoft\Windows\Maintenance\WinSAT'
            '\Microsoft\Windows\NetTrace\GatherNetworkInfo'
            '\Microsoft\Windows\Location\Notifications'
            # Windows Update uses the device census to pick feature updates, like the Appraiser
            '\Microsoft\Windows\Device Information\Device'
            '\Microsoft\Windows\Device Information\Device User'
        )
        TaskPatterns = @('MicrosoftEdgeUpdateTask*')
        # Microsoft's own low-latency advice is to leave send offload ON; without flow control a full queue drops packets.
        NicProperties = @('*FlowControl', '*LsoV2IPv4', '*LsoV2IPv6')
        # Key|value name
        Registry = @(
            'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search|AllowCortana'
            # Windows (UCPD driver) refuses this write from PowerShell. Widgets go with the Apps step
            'HKLM:\SOFTWARE\Policies\Microsoft\Dsh|AllowNewsAndInterests'
            'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot|TurnOffWindowsCopilot'
            'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot|TurnOffWindowsCopilot'
            'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Chat|ChatIcon'
            'HKLM:\SOFTWARE\Policies\Microsoft\Teams|DisableInstallation'
            'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU|NoAutoRebootWithLoggedOnUsers'
            'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects|VisualFXSetting'
            'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize|StartupDelayInMSec'
            'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender Security Center\Systray|HideSystray'
            'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU|AUOptions'
            'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore|SystemRestorePointCreationFrequency'
        )
    }
}

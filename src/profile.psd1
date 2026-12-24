# CS-FPS-OS profile: everything the script may change, as data.
# Rules (tests/Static.Tests.ps1 enforces them):
#   * Never touch anything in Protected: FACEIT / Steam / boot / logon / audio / network / update / VBS.
#   * No bcdedit, no hypervisor, no Secure Boot / TPM / HVCI / DEP / mitigation changes. FACEIT checks all of them.
@{
    # Written into audit reports.
    Version = '1.2.0'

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

    # Disabled (Start = 4). Missing services are skipped.
    Services = @(
        # Telemetry / diagnostics
        'DiagTrack', 'dmwappushservice', 'diagnosticshub.standardcollector.service', 'WerSvc',
        'wercplsupport', 'PcaSvc', 'InventorySvc', 'DPS', 'WdiServiceHost', 'WdiSystemHost',
        'TroubleshootingSvc', 'diagsvc', 'RetailDemo', 'wisvc', 'whesvc', 'WSAIFabricSvc',
        # Xbox (CS2 does not use them; XboxGipSvc is in Groups for Xbox pads)
        'XblAuthManager', 'XblGameSave', 'XboxNetApiSvc',
        # Remote access / sharing / legacy network
        'RemoteRegistry', 'RemoteAccess', 'SessionEnv', 'TermService', 'UmRdpService',
        'WinRM', 'RpcLocator', 'SharedAccess', 'iphlpsvc', 'IpxlatCfgSvc', 'lmhosts', 'LanmanServer',
        'WebClient', 'fdPHost', 'FDResPub', 'SSDPSRV', 'upnphost', 'lltdsvc', 'NetTcpPortSharing',
        'PeerDistSvc', 'p2psvc', 'p2pimsvc', 'PNRPsvc', 'PNRPAutoReg', 'NcdAutoSetup', 'NcaSvc',
        'CscService', 'workfolderssvc', 'TrkWks', 'MSiSCSI', 'SNMPTrap','ALG', 'AJRouter',
        'icssvc', 'WMPNetworkSvc', 'Wecsvc', 'ssh-agent',
        # Search indexer (SysMain is in Groups: kept on hard disks)
        'WSearch',
        # Maps / location / sensors / phone / wallet
        'MapsBroker', 'lfsvc', 'PhoneSvc',
        'SmsRouter', 'WalletService', 'SEMgrSvc', 'CDPSvc',
        # Smart card / mixed reality / kiosk / misc
        'ScDeviceEnum', 'SCardSvr', 'SCPolicySvc', 'CertPropSvc', 'spectrum', 'perceptionsimulation',
        'MixedRealityOpenXRSvc', 'SharedRealitySvc', 'AxInstSV', 'AppMgmt', 'EntAppSvc',
        'AssignedAccessManagerSvc', 'autotimesvc', 'WpcMonSvc', 'NaturalAuthentication', 'PushToInstall',
        'GraphicsPerfSvc', 'fhsvc', 'SDRSVC', 'wbengine',
        # Edge background updaters (WebView2 keeps working, it just stops auto-updating)
        'edgeupdate', 'edgeupdatem', 'MicrosoftEdgeElevationService'
    )

    # Per-user service templates: Start = 4 and UserServiceFlags = 0 stop the per-logon copy
    # (<name>_xxxxx) from being created at all.
    UserServices = @(
        'CDPUserSvc', 'OneSyncSvc', 'PimIndexMaintenanceSvc',
        'MessagingService', 'BcastDVRUserService', 'P9RdrService', 'CloudBackupRestoreSvc', 'cbdhsvc', 'NPSMSvc'
    )

    # Hardware-dependent groups. Each one is disabled only when its Detect test says the PC
    # does not need it. -KeepPrinter / -KeepBluetooth / -KeepWifi force a group on.
    #   Printer   a real (non-PDF/XPS) printer is installed
    #   Bluetooth a Bluetooth device is paired
    #   Wifi      a wireless adapter is connected, or the PC is a laptop
    #   Laptop    a battery exists (sensors drive auto-brightness / rotation)
    #   Touch     a touch screen or pen digitizer exists
    #   XboxPad   an Xbox controller or wireless adapter is connected
    #   Hdd       Windows is on a spinning disk (SysMain prefetch helps there)
    #   Domain    the PC is joined to a work/school domain
    Groups = @(
        @{ Name = 'Printing';        Detect = 'Printer';   Services = @('Spooler', 'PrintNotify', 'Fax', 'stisvc', 'WiaRpc'); UserServices = @('PrintWorkflowUserSvc') }
        @{ Name = 'Bluetooth';       Detect = 'Bluetooth'; Services = @('bthserv', 'BTAGService', 'BthAvctpSvc'); UserServices = @('BluetoothUserService', 'DeviceAssociationBrokerSvc', 'DevicePickerUserSvc', 'DevicesFlowUserSvc', 'ConsentUxUserSvc') }
        @{ Name = 'Wi-Fi / WWAN';    Detect = 'Wifi';      Services = @('WlanSvc', 'WwanSvc', 'dot3svc', 'wlpasvc', 'WFDSConMgrSvc', 'wcncsvc'); UserServices = @() }
        @{ Name = 'Laptop sensors';  Detect = 'Laptop';    Services = @('SensorService', 'SensrSvc', 'SensorDataService'); UserServices = @() }
        @{ Name = 'Touch / pen';     Detect = 'Touch';     Services = @(); UserServices = @('PenService') }
        @{ Name = 'Xbox controller'; Detect = 'XboxPad';   Services = @('XboxGipSvc'); UserServices = @() }
        @{ Name = 'SysMain (HDD)';   Detect = 'Hdd';       Services = @('SysMain'); UserServices = @() }
        @{ Name = 'Domain logon';    Detect = 'Domain';    Services = @('Netlogon'); UserServices = @() }
    )

    # Network adapter advanced properties, by standard / vendor registry keyword, so they work
    # whatever the driver language. A keyword is set only if the adapter has it and accepts the value.
    NicProperties = @{
        # Energy saving that adds wake-up latency or drops the link
        '*EEE' = '0'; 'EEE' = '0'; 'AdvancedEEE' = '0'; 'EEELinkAdvertisement' = '0'; 'EnableGreenEthernet' = '0'
        'GigaLite' = '0'; 'PowerSavingMode' = '0'; 'AutoDisableGigabit' = '0'; 'ULPMode' = '0'
        'SipsEnabled' = '0'; 'ReduceSpeedOnPowerDown' = '0'; '*SelectiveSuspend' = '0'
        # Latency over throughput
        '*InterruptModeration' = '0'; '*FlowControl' = '0'; '*LsoV2IPv4' = '0'; '*LsoV2IPv6' = '0'
        # Spread receive work over cores
        '*RSS' = '1'
    }
    # Protocol bindings turned off on physical adapters: link-layer discovery and SMB server.
    NicBindings = @('ms_lltdio', 'ms_rspndr', 'ms_lldp', 'ms_server')
    # DSCP 46 (Expedited Forwarding) on cs2.exe traffic. Wi-Fi WMM maps it to the Voice queue;
    # wired routers that honour DSCP prioritise it; others ignore it harmlessly.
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
        '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser'
        '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser Exp'
        '\Microsoft\Windows\Application Experience\ProgramDataUpdater'
        '\Microsoft\Windows\Application Experience\StartupAppTask'
        '\Microsoft\Windows\Application Experience\PcaPatchDbTask'
        '\Microsoft\Windows\Application Experience\MareBackup'
        '\Microsoft\Windows\Autochk\Proxy'
        '\Microsoft\Windows\Customer Experience Improvement Program\Consolidator'
        '\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip'
        '\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector'
        '\Microsoft\Windows\Feedback\Siuf\DmClient'
        '\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload'
        '\Microsoft\Windows\Windows Error Reporting\QueueReporting'
        '\Microsoft\Windows\DiskFootprint\Diagnostics'
        '\Microsoft\Windows\Power Efficiency Diagnostics\AnalyzeSystem'
        '\Microsoft\Windows\Maps\MapsUpdateTask'
        '\Microsoft\Windows\Maps\MapsToastTask'
        '\Microsoft\Windows\CloudExperienceHost\CreateObjectTask'
        '\Microsoft\Windows\Flighting\OneSettings\RefreshCache'
        '\Microsoft\Windows\Device Information\Device'
        '\Microsoft\Windows\Device Information\Device User'
        '\Microsoft\Windows\Shell\FamilySafetyMonitor'
        '\Microsoft\Windows\Shell\FamilySafetyRefreshTask'
        '\Microsoft\Windows\Maintenance\WinSAT'
        '\Microsoft\Windows\NetTrace\GatherNetworkInfo'
        '\Microsoft\Windows\Location\Notifications'
        '\Microsoft\XblGameSave\XblGameSaveTask'
    )
    # Wildcard task names (Edge / OneDrive updaters) under the root folder.
    TaskPatterns = @('MicrosoftEdgeUpdateTask*', 'OneDrive*')

    # Removed for all users and from the image (new users do not get them back).
    # Not restorable by -Restore; reinstall from Microsoft Store if needed.
    Appx = @(
        'Clipchamp.Clipchamp', 'Microsoft.BingNews', 'Microsoft.BingSearch', 'Microsoft.BingWeather',
        'Microsoft.Copilot', 'Microsoft.Windows.Copilot', 'Microsoft.Windows.Ai.Copilot.Provider',
        'Microsoft.Windows.CrossDevice', 'Microsoft.GamingApp', 'Microsoft.GetHelp', 'Microsoft.Getstarted',
        'Microsoft.Microsoft3DViewer', 'Microsoft.MicrosoftOfficeHub', 'Microsoft.MicrosoftSolitaireCollection',
        'Microsoft.MicrosoftStickyNotes', 'Microsoft.MixedReality.Portal', 'Microsoft.Office.OneNote',
        'Microsoft.OutlookForWindows', 'Microsoft.People', 'Microsoft.PowerAutomateDesktop', 'Microsoft.SkypeApp',
        'Microsoft.StartExperiencesApp', 'Microsoft.Todos', 'Microsoft.Wallet', 'Microsoft.Windows.DevHome',
        'Microsoft.WindowsAlarms', 'Microsoft.WindowsCamera', 'microsoft.windowscommunicationsapps',
        'Microsoft.WindowsFeedbackHub', 'Microsoft.WindowsMaps', 'Microsoft.WindowsSoundRecorder',
        'Microsoft.Xbox.TCUI', 'Microsoft.XboxApp', 'Microsoft.XboxGameOverlay', 'Microsoft.XboxGamingOverlay',
        'Microsoft.XboxSpeechToTextOverlay', 'Microsoft.XboxIdentityProvider', 'Microsoft.YourPhone',
        'Microsoft.ZuneMusic', 'Microsoft.ZuneVideo', 'MicrosoftCorporationII.MicrosoftFamily',
        'MicrosoftCorporationII.QuickAssist', 'MSTeams', 'MicrosoftTeams', 'Microsoft.549981C3F5F10',
        'MicrosoftWindows.Client.WebExperience', 'Microsoft.BingFinance', 'Microsoft.BingSports',
        'Microsoft.News', 'Microsoft.Messaging', 'Microsoft.OneConnect', 'Microsoft.Print3D'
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

    # Startup entries (Run keys) that stay enabled: game / voice / drivers / peripherals, security and VPN
    # software, password managers, OEM fan and power tools, touchpads, streaming tools. Everything else is switched off the same
    # way Task Manager does it (StartupApproved), so it is reversible.
    StartupKeep = 'steam|faceit|discord|teamspeak|ts3|mumble|nvidia|nvcontainer|amd|radeon|intel|igfx|realtek|rtk|audio|nahimic|sonic|voicemeeter|wave|poly|plantronics|jabra|sennheiser|epos|beyerdynamic|audeze|astro|turtle|creative|fiio|logi|razer|steelseries|zowie|hyperx|wooting|corsair|icue|glorious|pulsar|vaxee|lamzu|endgame|finalmouse|synaptics|syntp|elan|etd|ctfmon|armoury|asus|rog|msi|dragon|gigabyte|aorus|lenovo|vantage|legion|dell|alienware|omen|acer|predator|nitrosense|clevo|controlcenter|defender|securityhealth|bitdefender|kaspersky|avast|avg|eset|egui|norton|malwarebytes|mcafee|sophos|webroot|trend|avira|f-secure|panda|comodo|nordvpn|protonvpn|windscribe|mullvad|expressvpn|surfshark|wireguard|openvpn|tailscale|bitwarden|1password|keepass|dashlane|lastpass|yubi|obs|streamlabs|elgato|streamdeck|nvbroadcast|broadcast'

    # Registry values. HKCU applies to the account that runs the script.
    Registry = @(
        # --- svchost grouping: ~70 svchost.exe become ~20 ---
        @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control'; Name = 'SvcHostSplitThresholdInKB'; Kind = 'DWord'; Value = 0xFFFFFFFF }

        # --- Telemetry / ads / suggestions ---
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'AllowTelemetry'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'DoNotShowFeedbackNotifications'; Kind = 'DWord'; Value = 1 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo'; Name = 'DisabledByGroupPolicy'; Kind = 'DWord'; Value = 1 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableWindowsConsumerFeatures'; Kind = 'DWord'; Value = 1 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableCloudOptimizedContent'; Kind = 'DWord'; Value = 1 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableConsumerAccountStateContent'; Kind = 'DWord'; Value = 1 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'PublishUserActivities'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'EnableActivityFeed'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'EnableMmx'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\PushToInstall'; Name = 'DisablePushToInstall'; Kind = 'DWord'; Value = 1 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting'; Name = 'Disabled'; Kind = 'DWord'; Value = 1 }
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

        # --- Search, Widgets, Copilot, Recall, Chat, Teams, OneDrive ---
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search'; Name = 'SearchboxTaskbarMode'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search'; Name = 'BingSearchEnabled'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKCU:\Software\Policies\Microsoft\Windows\Explorer'; Name = 'DisableSearchBoxSuggestions'; Kind = 'DWord'; Value = 1 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Name = 'AllowCortana'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh'; Name = 'AllowNewsAndInterests'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot'; Name = 'TurnOffWindowsCopilot'; Kind = 'DWord'; Value = 1 }
        @{ Path = 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot'; Name = 'TurnOffWindowsCopilot'; Kind = 'DWord'; Value = 1 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name = 'DisableAIDataAnalysis'; Kind = 'DWord'; Value = 1 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Chat'; Name = 'ChatIcon'; Kind = 'DWord'; Value = 3 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Teams'; Name = 'DisableInstallation'; Kind = 'DWord'; Value = 1 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\OneDrive'; Name = 'DisableFileSyncNGSC'; Kind = 'DWord'; Value = 1 }

        # --- Edge in the background ---
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name = 'StartupBoostEnabled'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name = 'BackgroundModeEnabled'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name = 'HubsSidebarEnabled'; Kind = 'DWord'; Value = 0 }

        # --- Windows Update: downloads and installs as usual (FACEIT blocks unpatched PCs), but never restarts
        #     while you are logged on and never pushes drivers ---
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; Name = 'NoAutoRebootWithLoggedOnUsers'; Kind = 'DWord'; Value = 1 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'ExcludeWUDriversInQualityUpdate'; Kind = 'DWord'; Value = 1 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization'; Name = 'DODownloadMode'; Kind = 'DWord'; Value = 0 }

        # --- Game Bar / DVR off, Game Mode on ---
        @{ Path = 'HKCU:\System\GameConfigStore'; Name = 'GameDVR_Enabled'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'; Name = 'AppCaptureEnabled'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR'; Name = 'AllowGameDVR'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKCU:\Software\Microsoft\GameBar'; Name = 'UseNexusForGameBarEnabled'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKCU:\Software\Microsoft\GameBar'; Name = 'AutoGameModeEnabled'; Kind = 'DWord'; Value = 1 }
        @{ Path = 'HKCU:\Software\Microsoft\GameBar'; Name = 'AllowAutoGameMode'; Kind = 'DWord'; Value = 1 }

        # --- Scheduling: MMCSS real minimum (values under 10 are clamped to 20) ---
        @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'; Name = 'SystemResponsiveness'; Kind = 'DWord'; Value = 10 }

        # --- Mouse: no acceleration (CS2 uses raw input; this fixes the desktop/menus) ---
        @{ Path = 'HKCU:\Control Panel\Mouse'; Name = 'MouseSpeed'; Kind = 'String'; Value = '0' }
        @{ Path = 'HKCU:\Control Panel\Mouse'; Name = 'MouseThreshold1'; Kind = 'String'; Value = '0' }
        @{ Path = 'HKCU:\Control Panel\Mouse'; Name = 'MouseThreshold2'; Kind = 'String'; Value = '0' }

        # --- Desktop: no animations / transparency / background apps ---
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects'; Name = 'VisualFXSetting'; Kind = 'DWord'; Value = 2 }
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name = 'EnableTransparency'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKCU:\Control Panel\Desktop\WindowMetrics'; Name = 'MinAnimate'; Kind = 'String'; Value = '0' }
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarAnimations'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowTaskViewButton'; Kind = 'DWord'; Value = 0 }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Name = 'LetAppsRunInBackground'; Kind = 'DWord'; Value = 2 }
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications'; Name = 'GlobalUserDisabled'; Kind = 'DWord'; Value = 1 }

        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize'; Name = 'StartupDelayInMSec'; Kind = 'DWord'; Value = 0 }

        # --- Defender tray icon only (Defender itself stays on) ---
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender Security Center\Systray'; Name = 'HideSystray'; Kind = 'DWord'; Value = 1 }
    )
}

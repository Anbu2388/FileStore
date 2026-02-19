#!/bin/bash

cd "$(dirname "$(realpath "$0")")" || {
    echo "Failed to switch to script directory"
    exit 1
}

# Define variables
Destination="/opt/site24x7"
LicenseKey=""
AppName=""
ForceUpdate=false
Help=false
IsBehindProxy=false
ProxyHost=""
ProxyPort=0
ProxyUser=""
ProxyPassword=""
DisableAppFilter=false
OfflineInstall=false
EncryptedString=""
InitVector=""
DOWNLOAD_DOMAIN=""
SaltKey=""
ExporterHost=""
ExporterStatusPort=""
ExporterDataPort=""
AutoProfilerInstall=false
AutoProfilerHomePath=""

AgentVersion="7.1.2"

agentZipGLibcUrl="apminsight/agents/dotnet/linux/glibc/apminsight-dotnetcoreagent-linux.zip"
checksumGLibcUrl="apminsight/agents/dotnet/linux/glibc/apminsight-dotnetcoreagent-linux.zip.sha256"
agentZipName="apminsight-dotnetcoreagent-linux.zip"

IsUpdateFound=false

function InstallAgent() {
    if [ "$AutoProfilerInstall" = true ]; then
        InstallAgentForAutoProfiler
    else
        InstallAgentStandard
    fi
}

function InstallAgentStandard() {
    agentPath="$Destination/ApmInsightDotNetCoreAgent"
    PSScriptRoot=$(dirname "$(realpath "$0")")

    if [ "$OfflineInstall" = true ]; then
        if [ ! -d "$PSScriptRoot/Agent" ]; then
            Print "The Script is an Online Installer; remove the '-OfflineInstall' flag and try again."
            exit 1
        fi
    else
        DownloadAndExtractAgent
    fi

    if [ -f "$agentPath/version.info" ]; then
        installedAgentVersionString=$(cat "$agentPath/version.info")
        currentVersionNumber=${installedAgentVersionString//./}
        newVersionNumber=${AgentVersion//./}
        
        if [ "$currentVersionNumber" -lt "$newVersionNumber" ]; then
            IsUpdateFound=true
            userInput="Y"
            if [ "$ForceUpdate" = false ]; then
                read -p "APM Insight .NET core agent is already installed. Current version: $installedAgentVersionString. Upgrade to $AgentVersion? [Y/N] " userInput
            fi
            
            if [[ "$userInput" =~ ^[Nn]$ ]]; then
                Print "Keeping existing version $installedAgentVersionString."
                SetGlobalEnvironment "$agentPath"
            elif [[ "$userInput" =~ ^[Yy]$ ]]; then
                Print "Upgrading agent to version $AgentVersion..."
                CopyFiles "$agentPath"
                rm -rf dotnet_core_linux
            else
                Print "Invalid input. Exiting."
                exit 1
            fi
            Print "Setup complete for APM Insight .NET Core agent version $AgentVersion."
        elif [ "$currentVersionNumber" -eq "$newVersionNumber" ]; then
            Print "Agent version $installedAgentVersionString is already installed."
            SetGlobalEnvironment "$agentPath"
            Print "Setup verified for APM Insight .NET Core agent version $AgentVersion."
        else
            Print "Higher version detected. Upgrade will not proceed."
            exit 0
        fi
    else
        Print "Installing APM Insight .NET Core agent version $AgentVersion..."
        CopyFiles "$agentPath"
        if [ "$OfflineInstall" = false ]; then
            rm -rf dotnet_core_linux
        fi
        Print "Installation complete!"
        PrintUsageInstructions "$agentPath"
    fi
}

function InstallAgentForAutoProfiler() {
    Print "Installing APM Insight .NET Core agent in AutoProfiler mode..."
    Print "Library Path: $Destination"
    Print "Home Path: $AutoProfilerHomePath"
    
    PSScriptRoot=$(dirname "$(realpath "$0")")

    if [ "$OfflineInstall" = true ]; then
        if [ ! -d "$PSScriptRoot/Agent" ]; then
            Print "The Script is an Online Installer; remove the '-OfflineInstall' flag and try again."
            exit 1
        fi
    else
        DownloadAndExtractAgent
    fi
    
    CopyFilesForAutoProfiler
    
    if [ "$OfflineInstall" = false ]; then
        rm -rf dotnet_core_linux
    fi
    
    Print "AutoProfiler installation complete!"
    Print ""
    Print "Library files installed to: $Destination/ApmInsightDotNetCoreAgent"
    Print "Configuration files installed to: $AutoProfilerHomePath/ApmInsightDotNetCoreAgent"
    Print ""
}

function PrintUsageInstructions() {
    agentPath=$1
    scriptsPath="$agentPath/scripts"
    Print ""
    Print "╔════════════════════════════════════════════════════════════════════════╗"
    Print "║               Site24x7 APM Agent Successfully Installed!               ║"
    Print "╚════════════════════════════════════════════════════════════════════════╝"
    Print ""
    Print "Choose how to run your .NET application with APM monitoring:"
    Print ""
    Print "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    Print "  Method 1: Run specific .NET commands with monitoring"
    Print "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    Print "  Use the wrapper script:"
    Print ""
    Print "    $scriptsPath/run-dotnetapm.sh dotnet run"
    Print "    $scriptsPath/run-dotnetapm.sh dotnet YourApp.dll"
    Print ""
    Print "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    Print "  Method 2: Enable monitoring for your entire shell session"
    Print "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    Print "  Source the environment script (all child processes will be monitored):"
    Print ""
    Print "    source $scriptsPath/set-shell-env.sh"
    Print "    dotnet run    # Now monitored!"
    Print ""
    Print "  To make it permanent, add to your shell config:"
    Print ""
    Print "    echo 'source $scriptsPath/set-shell-env.sh' >> ~/.bashrc"
    Print ""
    Print "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    Print "  Additional Resources"
    Print "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    Print "  Documentation: https://www.site24x7.com/help/apm/dotnet-agent/"
    Print "  Self-Contained Apps: https://www.site24x7.com/help/apm/dotnet-agent/agent-loader-api.html"
    Print "  Uninstall: $agentPath/UninstallAgent.sh"
    Print ""
}

SetDownloadDomain() {
    case "${LicenseKey}" in
    eu_*) DOWNLOAD_DOMAIN="https://staticdownloads.site24x7.eu" ;;
    cn_*) DOWNLOAD_DOMAIN="https://staticdownloads.site24x7.cn" ;;
    in_*) DOWNLOAD_DOMAIN="https://staticdownloads.site24x7.in" ;;
    au_*) DOWNLOAD_DOMAIN="https://staticdownloads.site24x7.net.au" ;;
    jp_*) DOWNLOAD_DOMAIN="https://staticdownloads.site24x7.jp" ;;
    ca_*) DOWNLOAD_DOMAIN="https://staticdownloads.site24x7.ca" ;;
    uk_*) DOWNLOAD_DOMAIN="https://staticdownloads.site24x7.uk" ;;
    sa_*) DOWNLOAD_DOMAIN="https://staticdownloads.site24x7.sa" ;;
    aa_*|ab_*) DOWNLOAD_DOMAIN="http://staticdownloads.localsite24x7.com" ;;
    *) DOWNLOAD_DOMAIN="https://staticdownloads.site24x7.com" ;;
    esac
}

function DownloadAndExtractAgent() {
    SetDownloadDomain
    agentUrl="${DOWNLOAD_DOMAIN}/${agentZipGLibcUrl}"
    checksumUrl="${DOWNLOAD_DOMAIN}/${checksumGLibcUrl}"
    
    if ldd --version 2>/dev/null | grep -iqE "GNU libc|Free Software Foundation"; then
        echo "Detected glibc system"
    else
        echo "Detected musl system"
    fi

    Print "Downloading agent..."
    wget -q -O "$agentZipName" "$agentUrl" || { echo "Download failed"; exit 1; }

    Print "Downloading checksum..."
    wget -q -O "checksum.txt" "$checksumUrl" || { echo "Checksum download failed"; rm "$agentZipName"; exit 1; }

    actualChecksum=$(sha256sum "$agentZipName" | awk '{print tolower(substr($1, 1, 64))}')
    expectedChecksum=$(cat checksum.txt | tr '[:upper:]' '[:lower:]' | cut -c 1-64)

    if [ "$actualChecksum" != "$expectedChecksum" ]; then
        echo "Checksum verification failed!"
        rm "$agentZipName" "checksum.txt"
        exit 1
    fi
    echo "Checksum verified ✓"

    Print "Extracting agent..."
    unzip -q "$agentZipName" || { echo "Extraction failed"; rm "$agentZipName"; exit 1; }
    
    rm "$agentZipName" "checksum.txt"
}

function Print() {
    echo -e "$1"
}

function CopyFiles() {
    agentPath=$1
    mkdir -p "$agentPath"
    resolvedPath=$(realpath "$agentPath")

    # Backup old files
    [ -d "$resolvedPath/netstandard2.0" ] && find "$resolvedPath/netstandard2.0" -name "*.dll" -exec sh -c 'mv "$0" "${0%.dll}_old.dll"' {} \; 2>/dev/null
    [ -d "$resolvedPath/x64" ] && find "$resolvedPath/x64" -name "*.so" -exec sh -c 'mv "$0" "${0%.so}_old.so"' {} \; 2>/dev/null
    [ -d "$resolvedPath/x86" ] && find "$resolvedPath/x86" -name "*.so" -exec sh -c 'mv "$0" "${0%.so}_old.so"' {} \; 2>/dev/null

    CopyAgentFiles "$resolvedPath"
    ModifyConfiguration "$resolvedPath"
    CreateHelperScripts

    find "$resolvedPath/netstandard2.0" -type f -exec chmod +x {} \; 2>/dev/null
    [ -f "$resolvedPath/UninstallAgent.sh" ] && chmod +x "$resolvedPath/UninstallAgent.sh"
    [ -d "$resolvedPath/scripts" ] && chmod +x "$resolvedPath/scripts/"*.sh 2>/dev/null

    [ -d "$resolvedPath/DotNetCoreAgent" ] && ExecuteWithPrivilege chmod -R 777 "$resolvedPath/DotNetCoreAgent"

    SetFolderPermissions "$agentPath"
    CreateVersionInfoFile "$resolvedPath"
    SetGlobalEnvironment "$resolvedPath"
}

function CopyAgentFiles() {
    resolvedPath=$1
    PSScriptRoot=$(dirname "$(realpath "$0")")
    [ "$OfflineInstall" = false ] && PSScriptRoot="$PSScriptRoot/dotnet_core_linux"

    cp -r "$PSScriptRoot/Agent/DotNetCoreAgent" "$resolvedPath"
    cp -r "$PSScriptRoot/Agent/packages/x64" "$resolvedPath"
    cp -r "$PSScriptRoot/Agent/packages/x86" "$resolvedPath"
    mkdir -p "$resolvedPath/netstandard2.0"
    cp -r "$PSScriptRoot/Agent/packages/AnyCPU/." "$resolvedPath/netstandard2.0"
    
    # Copy scripts directory into ApmInsightDotNetCoreAgent
    if [ -d "$PSScriptRoot/Agent/packages/scripts" ]; then
        cp -r "$PSScriptRoot/Agent/packages/scripts" "$resolvedPath/"
    fi
    
    # Copy UninstallAgent.sh from package
    if [ -f "$PSScriptRoot/UninstallAgent.sh" ]; then
        cp "$PSScriptRoot/UninstallAgent.sh" "$resolvedPath/"
        chmod +x "$resolvedPath/UninstallAgent.sh"
    fi
}

function CopyFilesForAutoProfiler() {
    libPath="$Destination/ApmInsightDotNetCoreAgent"
    homePath="$AutoProfilerHomePath/ApmInsightDotNetCoreAgent"
    
    PSScriptRoot=$(dirname "$(realpath "$0")")
    [ "$OfflineInstall" = false ] && PSScriptRoot="$PSScriptRoot/dotnet_core_linux"
    
    # Create directories
    mkdir -p "$libPath"
    mkdir -p "$homePath"
    
    # Copy library files to Destination (all except DotNetCoreAgent)
    cp -r "$PSScriptRoot/Agent/packages/x64" "$libPath"
    cp -r "$PSScriptRoot/Agent/packages/x86" "$libPath"
    mkdir -p "$libPath/netstandard2.0"
    cp -r "$PSScriptRoot/Agent/packages/AnyCPU/." "$libPath/netstandard2.0"
    
    # Copy scripts directory
    if [ -d "$PSScriptRoot/Agent/packages/scripts" ]; then
        cp -r "$PSScriptRoot/Agent/packages/scripts" "$libPath/"
    fi
    
    # Copy UninstallAgent.sh
    if [ -f "$PSScriptRoot/UninstallAgent.sh" ]; then
        cp "$PSScriptRoot/UninstallAgent.sh" "$libPath/"
        chmod +x "$libPath/UninstallAgent.sh"
    fi
    
    # Copy DotNetCoreAgent (config) to AutoProfilerHomePath
    cp -r "$PSScriptRoot/Agent/DotNetCoreAgent" "$homePath"
    
    # Set permissions
    find "$libPath/netstandard2.0" -type f -exec chmod +x {} \; 2>/dev/null
    [ -d "$libPath/scripts" ] && chmod +x "$libPath/scripts/"*.sh 2>/dev/null
    
    ExecuteWithPrivilege chmod -R 777 "$homePath/DotNetCoreAgent"
    ExecuteWithPrivilege chmod -R 777 "$libPath"
    
    # Create version info in lib path
    echo "$AgentVersion" > "$libPath/version.info"
}

function ModifyConfiguration() {
    [ -z "$LicenseKey" ] && return

    local encrypt_output
    encrypt_output=$(encrypt_aes "$LicenseKey") || { Print "Error: Encryption failed"; exit 1; }

    IFS='|' read -r EncryptedString SaltKey InitVector <<< "$encrypt_output"

    agentPath=$1
    filePath="$agentPath/DotNetCoreAgent/apminsight.conf"
    
    if [ -f "$filePath" ]; then
        sed -i "s|license.key=.*|license.key=$EncryptedString|" "$filePath"
        sed -i "s|apminsight_agent_start_time=.*|apminsight_agent_start_time=$SaltKey|" "$filePath"
        sed -i "s|apminsight_agent_id=.*|apminsight_agent_id=$InitVector|" "$filePath"
        
        # Handle communication mode and exporter settings
        if [ -n "$ExporterHost" ] || [ -n "$ExporterStatusPort" ] || [ -n "$ExporterDataPort" ]; then
            # Using exporter service
            sed -i "s|manageengine_communication_mode=.*|manageengine_communication_mode=ExporterService|" "$filePath"
            [ -n "$ExporterHost" ] && sed -i "s|apm_exporter_host=.*|apm_exporter_host=$ExporterHost|" "$filePath"
            [ -n "$ExporterStatusPort" ] && sed -i "s|apm_exporter_status_port=.*|apm_exporter_status_port=$ExporterStatusPort|" "$filePath"
            [ -n "$ExporterDataPort" ] && sed -i "s|apm_exporter_data_port=.*|apm_exporter_data_port=$ExporterDataPort|" "$filePath"
        else
            # Direct communication mode
            sed -i "s|manageengine_communication_mode=.*|manageengine_communication_mode=direct|" "$filePath"
        fi
        
        if [ "$IsBehindProxy" = true ]; then
            sed -i "s/behind.proxy=false/behind.proxy=true/" "$filePath"
            sed -i "s/proxy.server.host=proxyserver/proxy.server.host=$ProxyHost/" "$filePath"
            sed -i "s/proxy.server.port=proxyport/proxy.server.port=$ProxyPort/" "$filePath"
            sed -i "s/proxy.auth.username=proxyuser/proxy.auth.username=$ProxyUser/" "$filePath"
            sed -i "s/proxy.auth.password=proxypassword/proxy.auth.password=$ProxyPassword/" "$filePath"
        fi
        
        [ "$DisableAppFilter" = true ] && DisableAppFilterInConfig "$filePath"
    fi
}

function DisableAppFilterInConfig() {
    local filePath=$1
    local keyValue="enable.appfilter=false"
    
    if grep -q "enable.appfilter=" "$filePath"; then
        sed -i "s/enable.appfilter=.*/enable.appfilter=false/" "$filePath"
    else
        echo "$keyValue" >> "$filePath"
    fi
}

function CreateHelperScripts() {
    # Scripts are already copied by CopyAgentFiles function
    # Just ensure they have execute permissions
    scriptsDir="$Destination/ApmInsightDotNetCoreAgent/scripts"
    if [ -d "$scriptsDir" ]; then
        chmod +x "$scriptsDir/"*.sh 2>/dev/null
    fi
}

function SetGlobalEnvironment() {
    agentPath=$1
    scriptsPath="$agentPath/scripts"
    
    # Clean up old env vars
    ExecuteWithPrivilege sed -i '/^CORECLR_ENABLE_PROFILING=/d' /etc/environment 2>/dev/null
    ExecuteWithPrivilege sed -i '/^CORECLR_PROFILER=/d' /etc/environment 2>/dev/null
    ExecuteWithPrivilege sed -i '/^CORECLR_PROFILER_PATH_64=/d' /etc/environment 2>/dev/null
    ExecuteWithPrivilege sed -i '/^CORECLR_PROFILER_PATH_32=/d' /etc/environment 2>/dev/null
    ExecuteWithPrivilege sed -i '/^DOTNET_STARTUP_HOOKS=/d' /etc/environment 2>/dev/null
    ExecuteWithPrivilege sed -i '/^S247_LICENSE_KEY=/d' /etc/environment 2>/dev/null
    ExecuteWithPrivilege sed -i '/^SITE24X7_APP_NAME=/d' /etc/environment 2>/dev/null
    ExecuteWithPrivilege sed -i '/^MANAGEENGINE_COMMUNICATION_MODE=/d' /etc/environment 2>/dev/null
    ExecuteWithPrivilege sed -i '/^DOTNETCOREAGENT_HOME=/d' /etc/environment 2>/dev/null
    ExecuteWithPrivilege sed -i '/^SITE24X7_SCRIPTS_PATH=/d' /etc/environment 2>/dev/null
    
    # Set agent home and scripts path
    echo "DOTNETCOREAGENT_HOME=$agentPath" | ExecuteWithPrivilege tee -a /etc/environment > /dev/null
    echo "SITE24X7_SCRIPTS_PATH=$scriptsPath" | ExecuteWithPrivilege tee -a /etc/environment > /dev/null
}

# Helper function to execute commands with or without sudo
function ExecuteWithPrivilege() {
    if [ "$EUID" -eq 0 ]; then
        # Already root, execute directly
        "$@"
    else
        # Not root, use sudo
        sudo "$@"
    fi
}

function ValidateParameters() {
    Destination=$(echo "$Destination" | xargs)
    LicenseKey=$(echo "$LicenseKey" | xargs)
    
    [ -z "$Destination" ] && Destination="/opt/site24x7"
    
    # AutoProfiler mode validation
    if [ "$AutoProfilerInstall" = true ]; then
        if [ -z "$AutoProfilerHomePath" ]; then
            Print "Error: -AutoProfilerHomePath is required when using -AutoProfilerInstall"
            exit 1
        fi
        # No need for license key in AutoProfiler mode
        return
    fi
    
    # Standard mode validation
    if [ "$IsBehindProxy" = true ]; then
        [ -z "$ProxyHost" ] && { Print "Error: -ProxyHost required"; exit 1; }
        [ "$ProxyPort" -eq 0 ] && { Print "Error: -ProxyPort required"; exit 1; }
    fi
}

function CreateVersionInfoFile() {
    echo "$AgentVersion" > "$1/version.info"
}

function CheckAdminRights() {
    if [ "$EUID" -ne 0 ]; then
        Print "Error: This script requires sudo privileges"
        exit 1
    fi
}

function SetFolderPermissions() {
    ACTUAL_USER=${SUDO_USER:-$USER}
    ExecuteWithPrivilege chown -R "$ACTUAL_USER":"$ACTUAL_USER" "$1"
    ExecuteWithPrivilege chmod -R 755 "$1"
}

function generate_random_key() {
    local size=${1:-32}
    openssl rand -base64 $size | tr -d '\n' | head -c $size
}

function encrypt_aes() {
    local originalStr="$1"
    
    if [ -z "$originalStr" ]; then
        echo "Error: No string for encryption" >&2
        return 1
    fi

    # Generate keys with exact byte lengths
    local SaltKey=$(openssl rand -base64 32 | tr -d '\n' | head -c 32)
    local InitVector=$(openssl rand -base64 16 | tr -d '\n' | head -c 16)
    
    # Validate lengths
    if [ ${#SaltKey} -ne 32 ]; then
        echo "Error: Generated key is not 32 bytes" >&2
        return 1
    fi
    
    if [ ${#InitVector} -ne 16 ]; then
        echo "Error: Generated IV is not 16 bytes" >&2
        return 1
    fi

    # Convert to hex for OpenSSL (256-bit key = 64 hex chars, 128-bit IV = 32 hex chars)
    local SaltKeyHex=$(printf "%s" "$SaltKey" | od -An -tx1 | tr -d ' \n')
	local InitVectorHex=$(printf "%s" "$InitVector" | od -An -tx1 | tr -d ' \n')
    
    # Validate hex lengths
    if [ ${#SaltKeyHex} -ne 64 ]; then
        echo "Error: Key hex conversion failed (expected 64 chars, got ${#SaltKeyHex})" >&2
        return 1
    fi
    
    if [ ${#InitVectorHex} -ne 32 ]; then
        echo "Error: IV hex conversion failed (expected 32 chars, got ${#InitVectorHex})" >&2
        return 1
    fi

    # Encrypt using AES-256-CBC (no -md, no -nosalt when using -K/-iv)
    local EncryptedString
    EncryptedString=$(echo -n "$originalStr" | openssl enc -aes-256-cbc -base64 -K "$SaltKeyHex" -iv "$InitVectorHex" 2>/dev/null)
    
    if [ $? -ne 0 ] || [ -z "$EncryptedString" ]; then
        echo "Error: Encryption failed" >&2
        return 1
    fi
    
    # Return base64 encrypted string with base64-encoded key and IV for safe storage
    echo "$EncryptedString|$SaltKey|$InitVector"
    return 0
}

# Parse arguments
while [ $# -gt 0 ]; do
    case "$1" in
        -Destination) Destination="$2"; shift 2 ;;
        -LicenseKey) LicenseKey="$2"; shift 2 ;;
        -AppName) AppName="$2"; shift 2 ;;
        -ForceUpdate) ForceUpdate=true; shift ;;
        -Help) Help=true; shift ;;
        -IsBehindProxy) IsBehindProxy=true; shift ;;
        -ProxyHost) ProxyHost="$2"; shift 2 ;;
        -ProxyPort) ProxyPort="$2"; shift 2 ;;
        -ProxyUser) ProxyUser="$2"; shift 2 ;;
        -ProxyPassword) ProxyPassword="$2"; shift 2 ;;
        -DisableAppFilter) DisableAppFilter=true; shift ;;
        -OfflineInstall) OfflineInstall=true; shift ;;
        -ExporterHost) ExporterHost="$2"; shift 2 ;;
        -ExporterStatusPort) ExporterStatusPort="$2"; shift 2 ;;
        -ExporterDataPort) ExporterDataPort="$2"; shift 2 ;;
        -AutoProfilerInstall) AutoProfilerInstall=true; shift ;;
        -AutoProfilerHomePath) AutoProfilerHomePath="$2"; shift 2 ;;
        *) echo "Unknown parameter: $1"; exit 1 ;;
    esac
done

[ "$Help" = true ] && {
    cat << 'HELP'
Site24x7 APM .NET Core Agent Installer

Usage: sudo ./InstallAgent.sh [OPTIONS]

Standard Installation Options:
  -Destination <path>       Install location (default: /opt/site24x7)
  -LicenseKey <key>         Site24x7 license key
  -AppName <name>           Application name
  -ForceUpdate              Force update without prompt
  -IsBehindProxy            Enable proxy
  -ProxyHost <host>         Proxy hostname
  -ProxyPort <port>         Proxy port
  -ProxyUser <user>         Proxy username
  -ProxyPassword <pass>     Proxy password
  -DisableAppFilter         Disable app filtering
  -OfflineInstall           Install from local files
  -ExporterHost <host>      APM exporter service host (default: localhost)
  -ExporterStatusPort <p>   APM exporter status port (default: 20021)
  -ExporterDataPort <p>     APM exporter data port (default: 20022)
  -Help                     Show this help

Communication Modes:
  - Direct: Agent sends data directly to Site24x7 (default)
  - Exporter: Agent sends data through local exporter service
            (enabled when any -Exporter* flag is provided)

Examples:
  # Standard installation
  sudo ./InstallAgent.sh -Destination /opt/site24x7 -LicenseKey your_key_here

  # Exporter mode installation
  sudo ./InstallAgent.sh -Destination /opt/site24x7 -LicenseKey your_key \
    -ExporterHost localhost -ExporterStatusPort 20021 -ExporterDataPort 20022

HELP
    exit 0
}

ValidateParameters
CheckAdminRights
InstallAgent
# **NanoPi R6C \- Setup Instruction**

## *Project: This is an instruction applicable to multiple projects*

Purchased from: https://www.aliexpress.com/item/1005005324820767.html  
More info at https://wiki.friendlyelec.com/wiki/index.php/NanoPi\_R6C

# **Step 1 \- Write SD image to SD Card**

## **NanoPi without eMMC**

SD image from 01\_SD card images  
Download Debian 12 (bookworm) Core No desktop environment, command line only  
`rk3588-sd-debian-bookworm-core-6.1-arm64-20240522.img.gz`  
from [CX Gateway](https://drive.google.com/drive/folders/1fAOCCGF_7QEPauSDnYOGSn6ahF3hWYY-) with the name `rk3588-sd-debian-bookworm-core-6.1-arm64-20250123.img.gz` to the dir.

```bash
diskutil list
# /dev/diskX
diskutil unmountDisk /dev/diskX

# Unzip and flash to SD Card
sudo dd if=rk3588-sd-debian-bookworm-core-6.1-arm64-20240522.img of=/dev/diskX bs=1m
```

## **NanoPi with eMMC**

Proceed to step 1 if a pre-flashed SD card is available. If not available please start from here  
   
~~SD image from [02\_SD-to-eMMC images](https://drive.google.com/drive/folders/1NjpFPnlZua0APcRv4itt6kQzYX0143Jh)~~  
~~Download Debian 12 (bookworm) Core No desktop environment, command line only~~  
~~`rk3588-eflasher-debian-bookworm-core-6.1-arm64-20240522.img.gz` at the same folder~~ 

Download eMMC image from [CX Gateway](https://drive.google.com/drive/folders/1fAOCCGF_7QEPauSDnYOGSn6ahF3hWYY-) with a name `rk3588-eflasher-debian-bookworm-core-6.1-arm64-20250123.img.gz` at the same folder

```bash
diskutil list
# /dev/diskX
diskutil unmountDisk /dev/diskX


# Unzip and flash to SD Card
sudo dd if=rk3588-eflasher-debian-bookworm-core-6.1-arm64-20240522.img of=/dev/diskX bs=1m
```

1. Marked SD in SD Card Holder is flashed with .img file for NanoPi R6C  
2. Insert flashed SD card in to NanoPi R6C whilst no power is connected   
3. Connect Power to NanoPi R6C  
4. NanoPi R6C lights will follow the process during OS installation from the SD card   
5. `![][image1]`  
6. Once the lights on the NanoPi R6C indicate Installation Done remove the SD card.  
7. The R6C will reboot  
8. Once rebooted confirm the OS is correctly installed via Alex, Hong or Abdur

# **Step 2 \- Login and setup**

## **Operating System Setup**

```bash
# Check https://unifi.ui.com/ to find IP address of NanoPi-R4S
ssh pi@192.168.97.xxx
# password: pi

# Add non-free to sources list by following below steps (run sudo apt install -y nano if nano isn’t installed)
`sudo nano /etc/apt/sources.list`

replace original ones:
# deb https://mirrors.aliyun.com/debian bookworm main non-free contrib
# deb-src https://mirrors.aliyun.com/debian bookworm main non-free contrib
##  deb https://mirrors.aliyun.com/debian-security bookworm-security main
##  deb-src https://mirrors.aliyun.com/debian-security bookworm-security main
# deb https://mirrors.aliyun.com/debian bookworm-backports main non-free contrib
# deb-src https://mirrors.aliyun.com/debian bookworm-backports main non-free contrib

# replace all with the following:

deb http://deb.debian.org/debian bookworm main contrib non-free non-free-firmware
deb http://deb.debian.org/debian bookworm-updates main contrib non-free non-free-firmware
deb http://deb.debian.org/debian bookworm-backports main contrib non-free non-free-firmware
deb http://security.debian.org/debian-security/ bookworm-security main contrib non-free non-free-firmware


# make ping available without root
sudo setcap cap_net_raw+ep /bin/ping

# set Australian timezone
sudo timedatectl set-timezone Australia/Sydney
# restart NTP server and check time saved in HW clock memory
systemctl restart ntp
sudo hwclock

sudo dpkg-reconfigure locales
# select en_AU.UTF-8 UTF-8

sudo apt update && sudo apt upgrade -y
# may also needed: perl wireless-tools
sudo apt install -y iputils-ping iptables coreutils usbutils zip ca-certificates curl build-essential avahi-daemon

# Add default user
sudo adduser eng
# password: SEE_TECH_INFO_FILE
sudo usermod -aG sudo eng

# set new hostname
# SEE_TECH_INFO_FILE for specific hostname
sudo hostnamectl set-hostname <<<<new_hostname>>>>>

# Configuring the Watchdog to reboot the system if system freezes
sudo nano /etc/systemd/system.conf


sudo su -
# change root password
passwd

# reboot to use the user and new hostname
reboot
```

Exit SSH session and re-login with the new user:

```bash
ssh eng@192.168.97.xxx
sudo deluser --remove-home pi

nmcli c
sudo nmcli con mod "Wired connection 1" con-name "wan"
sudo nmcli con mod "Wired connection 2" con-name "lan"
nmcli c

sudo nmcli con mod "Wired connection 3" con-name "4g"

# Connect WiFi, connect a temporary WiFi dongle.
nmcli dev wifi list
sudo nmcli dev wifi connect cx_wifi password cx@Friesian3
sudo nmcli dev wifi connect CXE_PhoneAP_001 password Carrot5?
sudo nmcli dev wifi connect jn_demo_tab password Carrot5!
sudo nmcli con mod CXE_PhoneAP_001 connection.autoconnect-priority 10
sudo nmcli con up cx_wifi

# Add WiFi network
# creates variables WIFI_SSID and WIFI_PSK to use in `nncli` to add a connection
WIFI_SSID=$(read -p "WiFi SSID: " ssid && echo "$ssid") && WIFI_PSK=$(wpa_passphrase ${WIFI_SSID} $(read -s -p "Password: " password && echo "$password") | grep -v '#psk=' | grep 'psk=' | cut -d'=' -f2)

# enter SSID and password
# wifi 1: CXE_PhoneAP_001 Carrot5?
# wifi 2: cx_wifi cx@Friesian3 (optional)

sudo nmcli connection add type wifi con-name ${WIFI_SSID} \
  ifname wlan0 ssid ${WIFI_SSID} \
  wifi-sec.key-mgmt wpa-psk wifi-sec.psk ${WIFI_PSK}
nmcli c

# set prioirity as needed. Higher numbers indicate higher priorities, default is 0
sudo nmcli con mod CXE_PhoneAP_001 connection.autoconnect-priority 10

# if needed, connect and check current wifi connections
sudo nmcli con up ${WIFI_SSID} && nmcli c
```

Set static IP addresses to LAN or WAN (optional)

```bash
sudo nmcli con mod "lan" ipv4.addresses SEE_TECH_INFO_FILE/24 ipv4.method manual && sudo nmcli connection up "lan"

sudo nmcli con mod "wan" ipv4.addresses SEE_TECH_INFO_FILE/24 ipv4.method manual && sudo nmcli connection up "wan"
```

# **Step 3 \- Install support software**

## **Install ControlMate Utilities**

```shell
curl -sL https://raw.githubusercontent.com/controlx-io/control-mate-utils/refs/heads/main/scripts/install_to_linux.sh | sudo -E bash -
sudo iptables -t nat -A PREROUTING -p tcp --dport 80 -j REDIRECT --to-port 9080
# to confirm run: sudo iptables -t nat -L
# or sudo iptables -t nat -v -L PREROUTING
# to delet: sudo iptables -t nat -D PREROUTING <rule line number>
# to save: sudo netfilter-persistent save

sudo apt-get install -y iptables-persistent

```

## **Install SoftEther VPN bridge**

Run the following:

```bash
TOKEN=ATCTT3xFfGN0GJunkejL5kdu-z77vF6JrOBe0KxDIMjwD9UV2iAak4RqwTu48xsWT5XnGrXI2UTwYQt803Zkn4sMeNPMfxvhWeaoMk3QCpKUi7xVQG_wZ7kF4TplqX1On4Z6e1nS7FnVgmcH1XyNC2UbqEiwLFw1pQzPslfKdJYIRCascUG0gBs=C202F20E

sudo su -c "bash <(wget --header 'Authorization: Bearer $TOKEN' \
  -O - https://api.bitbucket.org/2.0/repositories/control_x/gateway_setup_scripts/src/main/setup_vpn_bridge.sh)"

# enter the hub username password from SEE_TECH_INFO_FILE




### Temporary Bridge
# Create a bridge
ip link add br0 type bridge

# Add both interfaces to the bridge
ip link set eth1 master br0
ip link set tap_tap0 master br0

# Bring the bridge up
ip link set br0 up

# Move your IP from eth1 to the bridge
ip addr del 10.2.111.10/24 dev eth1
ip addr add 10.2.111.10/24 dev br0

```

## **Create a bridge tap0 and eth1**

```bash
sudo nmcli con add type bridge ifname br0 con-name "bridge0"
sudo nmcli con add type bridge-slave ifname eth1 master br0

sudo nmcli con mod "bridge0" ipv4.addresses 192.168.111.99/24 ipv4.method manual
# sudo nmcli con mod "bridge0" +ipv4.addresses 192.168.111.67/24
sudo nmcli connection up "bridge0"

sudo nmcli dev set tap_tap0 managed yes
sudo nmcli con add type tun mode tap ifname tap_tap0 master br0

# nmcli con edit "bridge-br0" - to edit in interactive method
# sudo ip link set tap_tap0 master br0
# sudo nmcli con delete <connaction_name>

# for manual WAN
sudo nmcli connection modify 'wan' ipv4.addresses '192.168.2.100/24' ipv4.gateway '192.168.2.99' ipv4.dns '8.8.8.8,8.8.4.4' ipv4.method manual && sudo nmcli connection down 'wan' && sudo nmcli connection down 'wan' && sudo nmcli connection up 'wan'

# for manual WAN - NO INTERNET
sudo nmcli connection modify 'wan' ipv4.addresses '10.2.2.100/24' ipv4.method manual 
sudo nmcli connection down 'wan' && sudo nmcli connection up 'wan'
```

modify `sudo nano /etc/init.d/vpnbridge_start` as below

```shell
sudo sed -i '/touch \$LOCK/a sleep 2\nip link set tap_tap0 master br0' /etc/init.d/vpnbridge_start
```

Old school:

```
${DAEMON} start
touch \$LOCK
#### add the following
sleep 2
ip link set tap_tap0 master br0
```

**\!\!\! Alternative (not tested)**

```
sudo nano /etc/systemd/system/tap-bridge.path
# add
[Unit]
Description=Monitor for tap_tap0 interface

[Path]
PathExists=/sys/class/net/tap_tap0

[Install]
WantedBy=multi-user.target
```

then

```
sudo nano /etc/systemd/system/tap-bridge.service
# add
[Unit]
Description=Set tap_tap0 master br0 after it appears
After=network.target

[Service]
Type=oneshot
ExecStart=/bin/bash -c "sleep 2 && ip link set tap_tap0 master br0"
User=root
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
```

then

```
sudo systemctl enable tap-bridge.path
sudo systemctl enable tap-bridge.service
sudo systemctl start tap-bridge.path
```

Almost done:

```

# reboot to test Bridge Setup and confirm the LAN cable is disconnected
sudo reboot

# use https://node-red-dev.controlx.io:5102/#!/0 to check if the Gateway appeared in the list.
# login via VPN and use the VPN from now on, to continue testing the VPN connection
# and finish the bridge setup by running the command below
# <NOT SURE IF THIS NEEDED> sudo nmcli connection down lan
```

## **Set WAN port to static**

```bash
sudo nmcli con mod "eth0" ipv4.address 192.168.2.100/24 ipv4.gateway 192.168.2.99 ipv4.dns 192.168.2.99 ipv4.method manual
sudo nmcli connection down "wan" && sudo nmcli connection up "wan"
```

## **Install NodeRED**

```bash
sudo apt-get install -y ca-certificates curl gnupg
# Using NodeJS 22
curl -fsSL https://deb.nodesource.com/setup_22.x -o nodesource_setup.sh && sudo -E bash nodesource_setup.sh
sudo apt-get install -y nodejs && sudo npm i -g node-red pm2 && pm2 install pm2-logrotate && pm2 startup
## run command the offered in the STDOUT after the previous set of commands executed
```

## **(Optional) Setup DHCP**

````bash
sudo apt install -y dnsmasq nmap

# Backup the original file:
sudo cp /etc/dnsmasq.conf /etc/dnsmasq.conf.$(date +%Y%m%d_%H%M%S).bak
# Then clear file and modify as below:
sudo truncate -s 0 /etc/dnsmasq.conf && sudo nano /etc/dnsmasq.conf
```
SEE_TECH_INFO_FILE
```

sudo systemctl restart dnsmasq
sudo systemctl status dnsmasq

# Test for DHCP server
sudo nmap --script broadcast-dhcp-discover -e en5
````

# **Step 4 \- Install Production Environment**

## **Clone Project Specific Repo**

```bash
# at https://bitbucket.org/control_x/<project_repo_name>/admin/access-tokens 
# generate new token for the repo

# start Node-RED
REPO_TOKEN=ATCTT3xF...............

cd ~ && git clone https://x-token-auth:$REPO_TOKEN@bitbucket.org/control_x/project_repo_name.git nodered_app && cd nodered_app && npm install
pm2 start nodered_app.json

# if the GW is used a HMI run the following
sudo iptables -t nat -A PREROUTING -p tcp --dport 80 -j REDIRECT --to-port 9080
# to confirm run: sudo iptables -t nat -L

sudo apt-get install -y iptables-persistent
# if iptables-persistent installed already run: sudo netfilter-persistent save
```

# **Step 5 \- Setup 4G Dongle**

1. Open https://www.optus.com.au/prepaid/activate  
2. Select Get Started  
3. Enter “Your SIM Number” located on card provided with the USB Modem, also record the SIM number in TECH\_INFO\_FILE  
4. Select “Get a new number”  
5. Select first available phone number, add to TECH\_INFO\_FILE and select Continue  
6. Press Select on 4GB My Data  
7. Payment option will pop up. Select Continue  
8. In ID type drop down menu select Medicare Card  
9. In Medicare card colour drop down menu select “Green”  
   1. Enter Medicare Number XXXXXX
   2. Enter name on card “Alexander Sharikov”  
   3. Individual Reference Number (IRN) “1”  
   4. Card Expiry Date xx/xxxx
   5. Title “Mr”  
10. Personal details selection will be displayed  
    1. First Name “Alexander”  
    2. Middle Name. Tick I don’t have a middle name  
    3. Last Name “Sharikov”  
    4. Email optus-sim@controlxengineering.com.au  
    5. Confirm Email optus-sim@controlxengineering.com.au  
    6. Date of Birth 17/11/1983  
    7. Enter Address: 3 Friesian Close, SANDGATE  NSW 2304  
11. Select the correct option in the Address drop down menu  
12. Press Agree and continue  
13. In Verify your account section. Select EMAIL and the click send secure code  
14. Access your ControlX Email account. You should have a email from optus with a verification code  
15. Enter the provided verification code  
16. In review selection to the right of page copy SIM Number and mobile number and add it to project tech info   
17. Select “I agree to the Terms and Conditions”  
18. Click Activate Sim

# **Step 6 (Optional) \- Install zigbee2mqtt**

Make sure a ZigBee bridge similar to https://www.ebay.com.au/itm/355628079836 is plugged in.

```bash
# find the device
lsusb
# Bus 001 Device 004: ID 10c4:ea60 Silicon Labs CP210x UART Bridge
# Bus 001 Device 003: ID 0424:ec00 Microchip Technology, Inc. (formerly SMSC) SMSC9512/9514 Fast Ethernet Adapter
# Bus 001 Device 002: ID 0424:9514 Microchip Technology, Inc. (formerly SMSC) SMC9514 Hub
# Bus 001 Device 001: ID 1d6b:0002 Linux Foundation 2.0 root hub

# find the device
sudo dmesg | grep cp210x

# make sure dialout
ls -l /dev/ttyUSB0
```

## **Install mosquitto**

```bash
# Install mosquitto using the package manager
sudo apt-get install mosquitto

# Modify the config
sudo nano /etc/mosquitto/mosquitto.conf
```

add the lines at the bottom:

```
listener 1883
protocol mqtt
allow_anonymous true
```

## **Install zigbee2mqtt**

```bash
# Build and configure
sudo mkdir /opt/zigbee2mqtt
sudo chown -R ${USER}: /opt/zigbee2mqtt
git clone --depth 1 https://github.com/Koenkk/zigbee2mqtt.git /opt/zigbee2mqtt
cd /opt/zigbee2mqtt
sudo apt install g++ make libsystemd-dev make
npm ci
# If this command fails and returns an ERR_SOCKET_TIMEOUT error, run this command instead: npm ci  --maxsockets 1

# Build the app
npm run build

# Set the config
cp /opt/zigbee2mqtt/data/configuration.example.yaml /opt/zigbee2mqtt/data/configuration.yaml
nano /opt/zigbee2mqtt/data/configuration.yaml

serial:
    # Location of CC2531 USB sniffer
    port: /dev/ttyUSB0
```

Running as a daemon with systemctl

```bash
# create a service
sudo nano /etc/systemd/system/zigbee2mqtt.service

# and copy config below
[Unit]
Description=zigbee2mqtt
After=network.target

[Service]
Environment=NODE_ENV=production
Type=notify
ExecStart=/usr/bin/node index.js
WorkingDirectory=/opt/zigbee2mqtt
StandardOutput=null
# inherit or null if you don't want Zigbee2MQTT messages filling syslog, for more options see systemd.exec(5)
StandardError=inherit
WatchdogSec=10s
Restart=always
RestartSec=10s
User=eng

[Install]
WantedBy=multi-user.target

# Install tools and start the service
sudo systemctl start zigbee2mqtt

# Show status
systemctl status zigbee2mqtt.service
sudo systemctl enable zigbee2mqtt.service
```

Configure the Temp sensor

1. Node-RED install https://flows.nodered.org/node/node-red-contrib-zigbee2mqtt  
2. Open http://192.168.xxx.xxx:8080  
3. Click at the top “PArmit Join (All)”  
4. At the device press and hold the RESET button for 3 seconds

Update zigbee2mqtt

```bash
# Run the update script from the Zigbee2MQTT directory
cd /opt/zigbee2mqtt
./update.sh
```

## **Install InfluxDB v2**

```shell
# Ubuntu and Debian
# Add the InfluxData key to verify downloads and add the repository
curl --silent --location -O https://repos.influxdata.com/influxdata-archive.key
gpg --show-keys --with-fingerprint --with-colons ./influxdata-archive.key 2>&1 \
| grep -q '^fpr:\+24C975CBA61A024EE1B631787C3D57159FC2F927:$' \
&& cat influxdata-archive.key \
| gpg --dearmor \
| sudo tee /etc/apt/keyrings/influxdata-archive.gpg > /dev/null \
&& echo 'deb [signed-by=/etc/apt/keyrings/influxdata-archive.gpg] https://repos.influxdata.com/debian stable main' \
| sudo tee /etc/apt/sources.list.d/influxdata.list
# Install influxdb
sudo apt-get update && sudo apt-get install influxdb2

# Set query lmit to 200MB
sudo nano /etc/influxdb/config.toml
query-memory-bytes = 200000000


# to stop
sudo systemctl start influxdb
# to stop
sudo systemctl stop influxdb
```

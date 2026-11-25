
BOX_IMAGE = ENV.fetch("BOX_IMAGE", "bento/ubuntu-24.04")

NODES = {
  "mx1"     => "192.168.57.21",
  "mx2"     => "192.168.57.22",
  "mail1"   => "192.168.57.23",
  "mail2"   => "192.168.57.24",
  "monitor" => "192.168.57.25"
}

Vagrant.configure("2") do |config|
  config.vm.box = BOX_IMAGE
  config.vm.boot_timeout = 1200

  NODES.each do |name, ip|
    config.vm.define name do |node|
      node.vm.hostname = name

      node.vm.network "private_network",
                      ip: ip

      node.vm.provider "virtualbox" do |vb|
        vb.name = "correo-#{name}"
        vb.memory = 1024
        vb.cpus = 1
      end

      node.vm.provision "shell", inline: <<-SHELL
        export DEBIAN_FRONTEND=noninteractive
        apt-get update -y
        apt-get install -y python3 sudo
      SHELL
    end
  end
end

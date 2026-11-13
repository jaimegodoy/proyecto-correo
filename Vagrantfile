
BOX_IMAGE = ENV.fetch("BOX_IMAGE", "bento/ubuntu-24.04")

# Maquinas del proyecto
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

  # Crear las cinco maquinas virtuales
  NODES.each do |name, ip|

    config.vm.define name do |node|

      node.vm.hostname = name

      # Red privada
      node.vm.network "private_network", ip: ip

      # Recursos de cada maquina
      node.vm.provider "virtualbox" do |vb|
        vb.name = "correo-#{name}"
        vb.memory = 1024
        vb.cpus = 1
      end

      # Instalar Python para Ansible
      node.vm.provision "shell", inline: <<-SHELL
        apt-get update
        apt-get install -y python3
      SHELL

    end

  end

end

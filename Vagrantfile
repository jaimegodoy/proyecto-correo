# -*- mode: ruby -*-
# Entorno local de pruebas. Lee instances.txt (nombre ip rol).
INSTANCIAS = File.readlines(File.join(__dir__, "instances.txt"))
  .map(&:strip)
  .reject { |l| l.empty? || l.start_with?("#") }
  .map(&:split)

Vagrant.configure("2") do |config|
  config.vm.box = "ubuntu/jammy64"
  config.vm.box_check_update = false
  config.ssh.insert_key = false

  INSTANCIAS.each do |nombre, ip, rol|
    config.vm.define nombre do |nodo|
      nodo.vm.hostname = nombre
      nodo.vm.network "private_network", ip: ip
      nodo.vm.provider "virtualbox" do |vb|
        vb.name   = nombre
        vb.memory = (rol == "monitor") ? 2048 : 1024
        vb.cpus   = (rol == "monitor") ? 2 : 1
      end
    end
  end
end

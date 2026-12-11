Vagrant.configure("2") do |config|
    config.vm.box = "debian/bookworm64"
    config.vm.box_version = "12.20250126.1"
    config.vm.hostname = "ahmed"
    
    config.vm.network "private_network", ip: "192.168.56.20", auto_config: false
    config.vm.provider "virtualbox" do |virtualbox|
        virtualbox.name = "ahmed"
        virtualbox.memory = 2048
        virtualbox.cpus = 2
    end

    config.vm.provision "linux", type: "shell", path: "provision/linux.sh"
    config.vm.provision "login", type: "shell", path: "provision/login.sh", env: { "PUBLIC_KEY" => File.exist?(File.expand_path("~/.ssh/ssh_key_vm.pub")) ? File.read(File.expand_path("~/.ssh/ssh_key_vm.pub")).strip : "" }
    config.vm.provision "verify", type: "shell", path: "provision/verify.sh"
end
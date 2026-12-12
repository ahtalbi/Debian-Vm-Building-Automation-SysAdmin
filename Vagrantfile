Vagrant.configure("2") do |config|
    key = File.expand_path("~/.ssh/ssh_key_vm")
    # to stop if the ssh keys are not setup good or run setup.sh if you forgot to
    unless File.exist?(key) && File.exist?("#{key}.pub")
        raise "SSH key setup failed" unless system("bash", File.join(__dir__, "setup.sh"))
    end

    # on apple silicon we can use ARM64 Debian box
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
    config.vm.provision "login", type: "shell", path: "provision/login.sh", env: { "PUBLIC_KEY" => File.read("#{key}.pub").strip }
    config.vm.provision "verify", type: "shell", path: "provision/verify.sh"
end

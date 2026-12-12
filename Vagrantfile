Vagrant.configure("2") do |config|
    key = File.expand_path("~/.ssh/ssh_key_vm")
    unless File.exist?(key) && File.exist?("#{key}.pub")
        raise "Incomplete SSH key pair at #{key}" if File.exist?(key) || File.exist?("#{key}.pub")
        require "fileutils"
        FileUtils.mkdir_p(File.dirname(key), mode: 0700)
        raise "Could not create SSH key" unless system("ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-f", key)
    end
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

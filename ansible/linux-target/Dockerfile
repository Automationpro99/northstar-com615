FROM ubuntu:24.04
RUN apt-get update && apt-get install -y --no-install-recommends openssh-server python3 sudo \
 && rm -rf /var/lib/apt/lists/* && mkdir -p /run/sshd && ssh-keygen -A \
 && useradd -m -s /bin/bash nelops && usermod -p '*' nelops \
 && echo "nelops ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/nelops
COPY nel_lab_ed25519.pub /home/nelops/.ssh/authorized_keys
RUN chown -R nelops:nelops /home/nelops/.ssh && chmod 700 /home/nelops/.ssh \
 && chmod 600 /home/nelops/.ssh/authorized_keys
CMD ["/usr/sbin/sshd", "-D", "-e"]

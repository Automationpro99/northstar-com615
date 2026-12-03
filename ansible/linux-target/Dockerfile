FROM ubuntu:24.04
# python3-apt and a populated package list are kept so that --check (preview) works:
# check mode does not refresh the apt cache, so with an empty list it cannot find any package (E3-L0a, E3-L0b).
RUN apt-get update && apt-get install -y --no-install-recommends openssh-server python3 python3-apt sudo \
 && mkdir -p /run/sshd && ssh-keygen -A \
 && useradd -m -s /bin/bash nelops && usermod -p '*' nelops \
 && echo "nelops ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/nelops
COPY nel_lab_ed25519.pub /home/nelops/.ssh/authorized_keys
RUN chown -R nelops:nelops /home/nelops/.ssh && chmod 700 /home/nelops/.ssh \
 && chmod 600 /home/nelops/.ssh/authorized_keys
CMD ["/usr/sbin/sshd", "-D", "-e"]

FROM debian:12-slim

# Install SSH server and basic utilities
RUN apt-get update && \
    apt-get install -y \
    openssh-server \
    sudo \
    vim \
    curl \
    wget \
    net-tools \
    iputils-ping \
    git \
    && rm -rf /var/lib/apt/lists/*

# Create SSH directory
RUN mkdir /var/run/sshd

# Create student user with password
RUN useradd -m -s /bin/bash student && \
    echo 'student:Lab@12345' | chpasswd && \
    usermod -aG sudo student

# Allow student to sudo without password
RUN echo 'student ALL=(ALL) NOPASSWD:ALL' >> /etc/sudoers

# SSH configuration for better compatibility
RUN sed -i 's/#*PermitRootLogin.*/PermitRootLogin no/' /etc/ssh/sshd_config && \
    sed -i 's/#*PasswordAuthentication.*/PasswordAuthentication yes/' /etc/ssh/sshd_config && \
    sed -i 's/#*PubkeyAuthentication.*/PubkeyAuthentication yes/' /etc/ssh/sshd_config && \
    sed -i 's/UsePAM.*/UsePAM no/' /etc/ssh/sshd_config && \
    echo "UsePAM no" >> /etc/ssh/sshd_config

# Expose SSH port
EXPOSE 22

# Create startup script with better initialization
RUN echo '#!/bin/bash\n\
set -e\n\
\n\
# Wait for network to be ready\n\
sleep 1\n\
\n\
# Regenerate SSH host keys if they do not exist\n\
if [ ! -f /etc/ssh/ssh_host_rsa_key ]; then\n\
    echo "Generating SSH host keys..."\n\
    ssh-keygen -A\n\
fi\n\
\n\
# Verify sshd config\n\
/usr/sbin/sshd -t || {\n\
    echo "ERROR: sshd configuration test failed"\n\
    exit 1\n\
}\n\
\n\
# Start SSH service in debug mode for better logging\n\
echo "Starting SSH daemon..."\n\
exec /usr/sbin/sshd -D -e' > /start.sh && \
    chmod +x /start.sh

# Set working directory
WORKDIR /home/student

# Start SSH daemon
CMD ["/start.sh"]

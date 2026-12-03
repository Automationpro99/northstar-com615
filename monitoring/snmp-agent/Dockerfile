FROM debian:bookworm-slim
ARG SNMP_AUTH
ARG SNMP_PRIV
RUN apt-get update && apt-get install -y --no-install-recommends snmpd snmp \
 && rm -rf /var/lib/apt/lists/*
RUN mkdir -p /var/lib/snmp \
 && echo "createUser nelmon SHA ${SNMP_AUTH} AES ${SNMP_PRIV}" > /var/lib/snmp/snmpd.conf
COPY snmpd.conf /etc/snmp/snmpd.conf
CMD ["snmpd", "-f", "-Lo"]

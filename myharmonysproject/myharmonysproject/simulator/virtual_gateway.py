import argparse
import hmac
import json
import random
import ssl
import time
from hashlib import sha256

try:
    import paho.mqtt.client as mqtt
except ImportError as exc:
    raise SystemExit("Please install paho-mqtt first: pip install paho-mqtt") from exc


def utc_hour():
    return time.strftime("%Y%m%d%H", time.gmtime())


def mqtt_password(secret, timestamp):
    return hmac.new(timestamp.encode("utf-8"), secret.encode("utf-8"), sha256).hexdigest()


class VirtualGateway:
    def __init__(self, host, device_id, secret, port=8883):
        self.host = host
        self.device_id = device_id
        self.secret = secret
        self.port = port
        self.state = {
            "Light": {"status": "OFF"},
            "Door": {"status": "LOCKED"},
            "AirConditioner": {
                "power": "OFF",
                "mode": "COOL",
                "temperature": 26,
                "humidity_target": 55,
                "brand": "Gree"
            },
            "Sensor": {"temperature": 25.5, "humidity": 56, "human_detected": True}
        }

    def connect(self):
        ts = utc_hour()
        client_id = f"{self.device_id}_0_0_{ts}"
        username = self.device_id
        password = mqtt_password(self.secret, ts)

        print(f"connecting host={self.host} port={self.port} client_id={client_id} username={username}", flush=True)
        self.client = mqtt.Client(client_id=client_id, protocol=mqtt.MQTTv311)
        self.client.username_pw_set(username, password)
        self.client.tls_set(cert_reqs=ssl.CERT_NONE, tls_version=ssl.PROTOCOL_TLS)
        self.client.tls_insecure_set(True)
        self.client.on_connect = self.on_connect
        self.client.on_disconnect = self.on_disconnect
        self.client.on_message = self.on_message
        self.client.connect(self.host, self.port, keepalive=60)

    def on_connect(self, client, userdata, flags, rc):
        print(f"connected rc={rc}", flush=True)
        client.subscribe(f"$oc/devices/{self.device_id}/sys/commands/#")
        client.subscribe(f"$oc/devices/{self.device_id}/sys/messages/down")
        self.report_properties()

    def on_disconnect(self, client, userdata, rc):
        print(f"disconnected rc={rc}", flush=True)

    def on_message(self, client, userdata, msg):
        payload = msg.payload.decode("utf-8", errors="ignore")
        print(f"downlink topic={msg.topic} payload={payload}", flush=True)
        request_id = self.get_request_id(msg.topic)
        try:
            data = json.loads(payload)
        except json.JSONDecodeError:
            return

        service_id = data.get("service_id")
        command_name = data.get("command_name")
        paras = data.get("paras", {})

        if service_id == "Light" and command_name == "SET_LIGHT":
            self.state["Light"]["status"] = paras.get("status", self.state["Light"]["status"])
        elif service_id == "Door" and command_name == "SetLock":
            self.state["Door"]["status"] = paras.get("status", self.state["Door"]["status"])
        elif service_id == "AirConditioner" and command_name == "SetAC":
            self.state["AirConditioner"].update({
                "power": paras.get("power", self.state["AirConditioner"]["power"]),
                "mode": paras.get("mode", self.state["AirConditioner"]["mode"]),
                "temperature": int(paras.get("temperature", self.state["AirConditioner"]["temperature"])),
                "humidity_target": int(paras.get("humidity_target", self.state["AirConditioner"]["humidity_target"])),
                "brand": paras.get("brand", self.state["AirConditioner"]["brand"])
            })

        if request_id:
            self.respond_command(request_id, service_id, command_name)
        self.report_properties()

    def get_request_id(self, topic):
        marker = "request_id="
        if marker not in topic:
            return ""
        return topic.split(marker, 1)[1]

    def respond_command(self, request_id, service_id, command_name):
        topic = f"$oc/devices/{self.device_id}/sys/commands/response/request_id={request_id}"
        payload = json.dumps({
            "result_code": 0,
            "response_name": "COMMAND_RESPONSE",
            "service_id": service_id,
            "command_name": command_name,
            "paras": {
                "result": 0
            }
        }, ensure_ascii=False)
        self.client.publish(topic, payload, qos=1)
        print(f"respond {payload}", flush=True)

    def report_properties(self):
        self.state["Sensor"]["temperature"] = round(self.state["Sensor"]["temperature"] + random.uniform(-0.2, 0.2), 1)
        self.state["Sensor"]["humidity"] = max(0, min(100, int(self.state["Sensor"]["humidity"] + random.uniform(-1, 1))))
        self.state["Sensor"]["human_detected"] = random.random() > 0.25
        services = []
        for service_id, properties in self.state.items():
            services.append({
                "service_id": service_id,
                "properties": properties,
                "event_time": time.strftime("%Y%m%dT%H%M%SZ", time.gmtime())
            })
        payload = json.dumps({"services": services}, ensure_ascii=False)
        topic = f"$oc/devices/{self.device_id}/sys/properties/report"
        self.client.publish(topic, payload, qos=1)
        print(f"report {payload}", flush=True)

    def run(self):
        self.connect()
        self.client.loop_start()
        while True:
            time.sleep(10)
            self.report_properties()


def main():
    parser = argparse.ArgumentParser(description="Virtual Huawei IoTDA gateway for competition demos.")
    parser.add_argument("--host", required=True, help="Device side MQTT host, for example xxx.st1.iotda-device.cn-north-4.myhuaweicloud.com")
    parser.add_argument("--device-id", required=True)
    parser.add_argument("--secret", required=True)
    parser.add_argument("--port", type=int, default=8883)
    args = parser.parse_args()

    gateway = VirtualGateway(args.host, args.device_id, args.secret, args.port)
    gateway.run()


if __name__ == "__main__":
    main()
    def on_disconnect(self, client, userdata, rc):
        print(f"disconnected rc={rc}", flush=True)

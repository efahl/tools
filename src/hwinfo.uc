#!/usr/bin/ucode -S

// More details on ubus plugins at
//   https://github.com/openwrt/rpcd/blob/master/examples/ucode/example-plugin.uc
//
// Save this file in /usr/share/rpcd/ucode/ so that it is auto-read
// when rpcd starts/restarts.
//
//   $ cp hwinfo.uc /usr/share/rpcd/ucode/
//   $ service rpcd restart
//
//   $ ubus -v list hwinfo
//   $ ubus call hwinfo temps '{"units": "K"}'
//   $ ubus call hwinfo freqs

"use strict";

let ubus = require("ubus").connect();
import { glob, readfile } from "fs";

const CPU = "/sys/devices/system/cpu";
const TEM = "/sys/class/thermal";

let tzones = {};
for (let z in glob(`${TEM}/thermal_zone*`)) {
	let type = readfile(`${z}/type`);
	if (type) {
		tzones[z] = trim(type);
	}
}

let pgroups = {};
for (let p in glob(`${CPU}/cpufreq/policy*`)) {
	let c = readfile(`${p}/affected_cpus`);
	if (c) {
		pgroups[p] = split(trim(c), " ");
	}
}

let plugin = {
	hwinfo: {
		freqs: {
			call: function() {
				let result = {};
				for (let p, c in pgroups) {
					let freq = readfile(`${p}/scaling_cur_freq`);
					for (let cpu in c) {
						result[`cpu${cpu}`] = int(freq);
					}
				}
				return result;
			},
		},

		temps: {
			args: {
				units: "string",
			},
			call: function(request) {
				let units = request?.args.units || "C";
				let result = {};
				for (let z, t in tzones) {
					let temp = readfile(`${z}/temp`) / 1000.0;
					switch (units) {
						case "C": break;
						case "K": temp = temp       + 273.15; break;
						case "F": temp = temp * 9/5 +  32.00; break;
						case "R": temp = temp * 9/5 + 491.67; break;
						default: return {"units error": units};
					}
					result[t] = temp;
				}
				return result;
			},
		},
	},
};

// Uncomment these lines to test using 'ucode hwinfo.uc':
// printf("%.2J\n", plugin.hwinfo.temps.call());
// printf("%.2J\n", plugin.hwinfo.temps.call({args:{units:"K"}}));
// printf("%.2J\n", plugin.hwinfo.freqs.call());

return plugin;

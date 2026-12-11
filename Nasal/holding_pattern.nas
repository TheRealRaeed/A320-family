# CONSTANTS

var RAD2DEG = 57.2957795;
var DEG2RAD = 0.017453292519943295;
var htree = "/autopilot/hold/";

var _wrap360 = func(deg) {
	var d = math.mod(deg, 360);
	if (d < 0) {
		d += 360;
	}
	return d;
};

var _resolveHoldFixLatLon = func(ident) {
	if (ident == nil or ident == "") {
		return nil;
	}

	var fpc = nil;
	if (contains(globals, "fmgc") and fmgc != nil and contains(fmgc, "flightPlanController")) {
		fpc = fmgc.flightPlanController;
	}
	if (fpc != nil and size(fpc.flightplans) > 2 and fpc.flightplans[2] != nil) {
		var fp = fpc.flightplans[2];
		var planSize = fp.getPlanSize();
		for (var i = 0; i < planSize; i += 1) {
			var wp = fp.getWP(i);
			if (wp != nil and (wp.wp_name == ident or wp.id == ident) and wp.lat != nil and wp.lon != nil) {
				return [wp.lat, wp.lon];
			}
		}
	}

	var candidates = positioned.findFixesByIdent(ident);
	if (size(candidates) == 0) {
		candidates = positioned.findNavaidsByIdent(ident);
	}
	if (size(candidates) == 0) {
		candidates = positioned.findAirportsByIdent(ident);
	}
	if (size(candidates) == 0) {
		return nil;
	}

	var acPos = geo.aircraft_position();
	var best = candidates[0];
	var bestDist = nil;

	if (acPos != nil) {
		foreach (var c; candidates) {
			var cCoord = geo.Coord.new();
			cCoord.set_latlon(c.lat, c.lon);
			var d = acPos.distance_to(cCoord);
			if (bestDist == nil or d < bestDist) {
				bestDist = d;
				best = c;
			}
		}
	}

	return [best.lat, best.lon];
};

var hold = {
	init : func {
		me.UPDATE_INTERVAL = 0.05;
		me.loopid = 0;
		me.timer_started = 0;
		me.start_time = 0;
		me.last_plot_sig = "";
		me.was_active = 0;

		setprop(htree ~ "track-magnetic-deg", 0);
		setprop(htree ~ "corrected-hold-time", 60);
		setprop(htree ~ "count", 0);
		setprop(htree ~ "phase", 0);
		setprop(htree ~ "entry", 0);

		setprop("/autopilot/auto-hold/enable-track", 0);
		setprop("/autopilot/auto-hold/track", 0);
		setprop("/autopilot/auto-hold/track-error-deg", 0);

		me.reset();
	},

	update : func {
		var hold_time = getprop(htree ~ "hold-time");
		if (hold_time == nil) hold_time = 60;

		var hold_direction = getprop(htree ~ "hold-direction");
		if (hold_direction == nil or hold_direction == "") hold_direction = "Right";

		var hold_radial = getprop(htree ~ "hold-radial");
		if (hold_radial == nil) hold_radial = 0;

		var hold_altitude = getprop(htree ~ "altitude");
		if (hold_altitude == nil) hold_altitude = 0;

		var active = getprop(htree ~ "active");
		if (active == nil) active = 0;

		var entry = getprop(htree ~ "entry");
		if (entry == nil) entry = 0;

		var phase = getprop(htree ~ "phase");
		if (phase == nil) phase = 0;

		var hdg = getprop("/orientation/heading-magnetic-deg");
		if (hdg == nil) hdg = 0;

		var fix = getprop(htree ~ "fix");
		if (fix == nil) fix = "";

		var brg = hdg;
		var gs = getprop("/velocities/groundspeed-kt");
		if (gs == nil) gs = 0;

		var count = getprop(htree ~ "count");
		if (count == nil) count = 0;

		if (active != 1) {
			if (me.was_active == 1) {
				me.was_active = 0;
				me.last_plot_sig = "";
				var fpc = nil;
				if (contains(globals, "fmgc") and fmgc != nil and contains(fmgc, "flightPlanController")) {
					fpc = fmgc.flightPlanController;
				}
				if (fpc != nil and size(fpc.flightplans) > 2 and fpc.flightplans[2] != nil) {
					_clearHoldWPs(fpc.flightplans[2]);
					fpc.flightPlanChanged(2);
				}
			}
			setprop("/autopilot/auto-hold/enable-track", 0);
			setprop(htree ~ "count", 0);
			setprop(htree ~ "phase", 0);
			return;
		}
		me.was_active = 1;

		if (fix != "") {
			var wpCoords = _resolveHoldFixLatLon(fix);
			if (wpCoords == nil) {
				return;
			}
			var y = wpCoords[0];
			var x = wpCoords[1];
			if (x == nil or y == nil) {
				return;
			}

			var leg_distance = (gs * (hold_time / 3600)) / 60;
			var turn_diameter = ((gs * 120) / (3600 * math.pi)) / 60;

			var right1 = _wrap360(45 + hold_radial);
			var right2 = _wrap360(90 + hold_radial);
			var right3 = _wrap360(180 + hold_radial);
			var left1 = _wrap360(hold_radial - 45);
			var left2 = _wrap360(hold_radial - 90);
			var left3 = _wrap360(hold_radial - 180);

			var x1 = nil; var y1 = nil;
			var x2 = nil; var y2 = nil;
			var x3 = nil; var y3 = nil;
			var x4 = nil; var y4 = nil;
			var x5 = nil; var y5 = nil;
			var x6 = nil; var y6 = nil;
			var x7 = nil; var y7 = nil;
			var x8 = nil; var y8 = nil;

			if (hold_direction == "Right") {
				x1 = x + (turn_diameter * math.sqrt(2)) * math.sin(right1 * DEG2RAD);
				y1 = y + (turn_diameter * math.sqrt(2)) * math.cos(right1 * DEG2RAD);
				x2 = x + 2 * turn_diameter * math.sin(right2 * DEG2RAD);
				y2 = y + 2 * turn_diameter * math.cos(right2 * DEG2RAD);
				x3 = x2 + leg_distance * math.sin(right3 * DEG2RAD);
				y3 = y2 + leg_distance * math.cos(right3 * DEG2RAD);
				x4 = x1 + (leg_distance + 2 * turn_diameter) * math.sin(right3 * DEG2RAD);
				y4 = y1 + (leg_distance + 2 * turn_diameter) * math.cos(right3 * DEG2RAD);
				x5 = x + leg_distance * math.sin(right3 * DEG2RAD);
				y5 = y + leg_distance * math.cos(right3 * DEG2RAD);
				x6 = x5 + turn_diameter * math.sin(left1 * DEG2RAD);
				y6 = y5 + turn_diameter * math.cos(left1 * DEG2RAD);
				x7 = x5 + turn_diameter * math.sin(right2 * DEG2RAD);
				y7 = y5 + turn_diameter * math.cos(right2 * DEG2RAD);
				x8 = x5 + (leg_distance / 2) * math.sin(hold_radial * DEG2RAD);
				y8 = y5 + (leg_distance / 2) * math.cos(hold_radial * DEG2RAD);
			} else {
				x1 = x + (turn_diameter * math.sqrt(2)) * math.sin(left1 * DEG2RAD);
				y1 = y + (turn_diameter * math.sqrt(2)) * math.cos(left1 * DEG2RAD);
				x2 = x + 2 * turn_diameter * math.sin(left2 * DEG2RAD);
				y2 = y + 2 * turn_diameter * math.cos(left2 * DEG2RAD);
				x3 = x2 + leg_distance * math.sin(left3 * DEG2RAD);
				y3 = y2 + leg_distance * math.cos(left3 * DEG2RAD);
				x4 = x1 + (leg_distance + 2 * turn_diameter) * math.sin(left3 * DEG2RAD);
				y4 = y1 + (leg_distance + 2 * turn_diameter) * math.cos(left3 * DEG2RAD);
				x5 = x + leg_distance * math.sin(left3 * DEG2RAD);
				y5 = y + leg_distance * math.cos(left3 * DEG2RAD);
				x6 = x5 + turn_diameter * math.sin(right1 * DEG2RAD);
				y6 = y5 + turn_diameter * math.cos(right1 * DEG2RAD);
				x7 = x5 + turn_diameter * math.sin(left2 * DEG2RAD);
				y7 = y5 + turn_diameter * math.cos(left2 * DEG2RAD);
				x8 = x5 + (leg_distance / 2) * math.sin(hold_radial * DEG2RAD);
				y8 = y5 + (leg_distance / 2) * math.cos(hold_radial * DEG2RAD);
			}

			setprop("/autopilot/auto-hold/point[0]/x", x);
			setprop("/autopilot/auto-hold/point[0]/y", y);
			setprop("/autopilot/auto-hold/point[1]/x", x1);
			setprop("/autopilot/auto-hold/point[1]/y", y1);
			setprop("/autopilot/auto-hold/point[2]/x", x2);
			setprop("/autopilot/auto-hold/point[2]/y", y2);
			setprop("/autopilot/auto-hold/point[3]/x", x3);
			setprop("/autopilot/auto-hold/point[3]/y", y3);
			setprop("/autopilot/auto-hold/point[4]/x", x4);
			setprop("/autopilot/auto-hold/point[4]/y", y4);
			setprop("/autopilot/auto-hold/point[5]/x", x5);
			setprop("/autopilot/auto-hold/point[5]/y", y5);

			# Quantize groundspeed/geometry to avoid re-plotting on tiny speed jitter
			var gs_bucket = math.round(gs / 5) * 5;
			var sig = sprintf("%s|%s|%.1f|%.1f|%d|%d",
				fix, hold_direction, hold_radial, hold_time, hold_altitude, gs_bucket);
			if (sig != me.last_plot_sig) {
				me.last_plot_sig = sig;
				plot_hold();
			}

			var diff1 = _wrap360(hold_radial - brg);
			var diff2 = _wrap360(brg - hold_radial);

			# Disable Autopilot Controls while auto-holding
			setprop("/it-autoflight/input/ap1", 0);

			if (phase == 0) {
				if ((diff1 <= 110) or (diff2 <= 70)) {
					entry = 0; ## Direct Entry
					setprop(htree ~ "phase", 1);
				} elsif ((diff1 > 110) and (diff2 <= 180)) {
					entry = 2; ## Teardrop Entry
					setprop(htree ~ "phase", 7);
				} else {
					entry = 1; ## Parallel Entry
					setprop(htree ~ "phase", 7);
				}
				setprop(htree ~ "entry", entry);
			} elsif (phase == 7) { ## Fly Entry Phase
				var reached = flyto(y, x);
				if (reached == 0) {
					if ((diff1 <= 110) or (diff2 <= 70)) {
						entry = 0; ## Direct Entry
						setprop(htree ~ "phase", 1);
					} elsif ((diff1 > 110) and (diff2 <= 180)) {
						entry = 2; ## Teardrop Entry
						setprop(htree ~ "phase", 7);
					} else {
						entry = 1; ## Parallel Entry
						setprop(htree ~ "phase", 7);
					}
					setprop(htree ~ "entry", entry);
				} else {
					if (entry == 1) { ## Parallel Entry
						setprop(htree ~ "phase", 8);
					} else { ## Teardrop (entry 2)
						setprop(htree ~ "phase", 4);
					}
				}
			} elsif (phase == 1) { ## Fly to Fix
				var reached = flyto(y, x);
				if (reached == 0) {
					if ((diff1 <= 110) or (diff2 <= 70)) {
						entry = 0; ## Direct Entry
						setprop(htree ~ "phase", 1);
					} elsif ((diff1 > 110) and (diff2 <= 180)) {
						entry = 2; ## Teardrop Entry
						setprop(htree ~ "phase", 7);
					} else {
						entry = 1; ## Parallel Entry
						setprop(htree ~ "phase", 7);
					}
					setprop(htree ~ "entry", entry);
				} else {
					setprop(htree ~ "phase", 3);
				}
			} elsif (phase == 2) { ## Fly to point 1
				setprop(htree ~ "count", 1);
				if (flyto(y1, x1) == 1)
					setprop(htree ~ "phase", 3);
			} elsif (phase == 3) { ## Fly to point 2
				if (flyto(y2, x2) == 1)
					setprop(htree ~ "phase", 4);
			} elsif (phase == 4) { ## Fly to point 3
				setprop(htree ~ "count", 1);
				if (flyto(y3, x3) == 1)
					setprop(htree ~ "phase", 6);
			} elsif (phase == 5) { ## Fly to point 4
				if (flyto(y4, x4) == 1)
					setprop(htree ~ "phase", 1);
			} elsif (phase == 6) { ## Fly to point 5
				if (flyto(y5, x5) == 1)
					setprop(htree ~ "phase", 1);
			} elsif (phase == 8) {
				setprop(htree ~ "count", 1);
				if (flyto(y6, x6) == 1)
					setprop(htree ~ "phase", 9);
			} elsif (phase == 9) {
				if (flyto(y7, x7) == 1)
					setprop(htree ~ "phase", 10);
			} elsif (phase == 10) {
				if (flyto(y8, x8) == 1)
					setprop(htree ~ "phase", 1);
			}
		}
	},
	reset : func {
		me.loopid += 1;
		me._loop_(me.loopid);
	},
	_loop_ : func(id) {
		id == me.loopid or return;
		me.update();
		settimer(func { me._loop_(id); }, me.UPDATE_INTERVAL);
	}
};
var _isHoldWPName = func(name) {
	if (name == nil or name == "") return 0;
	if (name == "HFIX") return 1;
	for (var i = 1; i <= 5; i += 1) {
		if (name == ("HPT" ~ i)) return 1;
	}
	return 0;
};

var _clearHoldWPs = func(fp) {
	var n = fp.getPlanSize();
	for (var i = n - 1; i >= 0; i -= 1) {
		var wp = fp.getWP(i);
		if (wp != nil and _isHoldWPName(wp.wp_name)) {
			fp.deleteWP(i);
		}
	}
};

var plot_hold = func(insert_idx = nil) {
	var plan = 2;
	var fpc = nil;
	if (contains(globals, "fmgc") and fmgc != nil and contains(fmgc, "flightPlanController")) {
		fpc = fmgc.flightPlanController;
	}
	if (fpc == nil or size(fpc.flightplans) <= plan or fpc.flightplans[plan] == nil) {
		logprint(LOG_WARN, "plot_hold: flightPlanController or main flightplan[2] not available");
		return;
	}

	var coords = [
		["HFIX", getprop("/autopilot/auto-hold/point[0]/y"), getprop("/autopilot/auto-hold/point[0]/x")],
		["HPT1", getprop("/autopilot/auto-hold/point[1]/y"), getprop("/autopilot/auto-hold/point[1]/x")],
		["HPT2", getprop("/autopilot/auto-hold/point[2]/y"), getprop("/autopilot/auto-hold/point[2]/x")],
		["HPT3", getprop("/autopilot/auto-hold/point[3]/y"), getprop("/autopilot/auto-hold/point[3]/x")],
		["HPT4", getprop("/autopilot/auto-hold/point[4]/y"), getprop("/autopilot/auto-hold/point[4]/x")],
		["HPT5", getprop("/autopilot/auto-hold/point[5]/y"), getprop("/autopilot/auto-hold/point[5]/x")]
	];

	foreach (var pt; coords) {
		if (pt[1] == nil or pt[2] == nil) {
			logprint(LOG_WARN, "plot_hold: missing hold point coordinates");
			return;
		}
	}

	var fp = fpc.flightplans[plan];
	_clearHoldWPs(fp);

	var idx = insert_idx;
	if (idx == nil or idx < 0 or idx > fp.getPlanSize()) {
		idx = fp.getPlanSize();
	}

	foreach (var pt; coords) {
		var coord = geo.Coord.new();
		coord.set_latlon(pt[1], pt[2]);
		fp.insertWP(createWP(coord, pt[0], "pseudo"), idx);
		idx += 1;
	}

	fpc.flightPlanChanged(plan);
};

setlistener("sim/signals/fdm-initialized", func {
	hold.init();
});
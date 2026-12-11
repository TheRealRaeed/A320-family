var htree = "/autopilot/hold/";
var holdPage = {
	title: [nil, nil, nil],
	subtitle: [nil, nil],
	arrowsMatrix: [[0, 0, 0, 0, 0, 0],[0, 0, 0, 0, 0, 0]],
	arrowsColour: [["ack", "ack", "ack", "ack", "ack", "ack"],["ack", "ack", "ack", "ack", "ack", "ack"]],
	L1: [nil, nil, "ack"], # content, title, colour
	L2: [nil, nil, "ack"],
	L3: [nil, nil, "ack"],
	L4: [nil, nil, "ack"],
	L5: [nil, nil, "ack"],
	L6: [nil, nil, "ack"],
	C1: [nil, nil, "ack"],
	C2: [nil, nil, "ack"],
	C3: [nil, nil, "ack"],
	C4: [nil, nil, "ack"],
	C5: [nil, nil, "ack"],
	C6: [nil, nil, "ack"],
	R1: [nil, nil, "ack"],
	R2: [nil, nil, "ack"],
	R3: [nil, nil, "ack"],
	R4: [nil, nil, "ack"],
	R5: [nil, nil, "ack"],
	R6: [nil, nil, "ack"],
	scroll: 0,
	vector: [],
	index: nil,
	computer: nil,
	new: func(computer, waypoint) {
		var hp = {parents:[holdPage]};
		hp.computer = computer;
		hp.waypoint = waypoint;
		hp.holdData = {
			hold_heading_radial_deg: math.round(waypoint.leg_bearing),
			hold_is_left_handed: 0,
			hold_is_distance: 0,
			hold_distance: 0,
			hold_time: 90,
			speed_cstr: 230,
		};
		if (waypoint.speed_cstr) {
			hp.holdData.speed_cstr = waypoint.speed_cstr;
		}

		if (waypoint.fly_type == 'Hold') {
			hp.holdData.hold_heading_radial_deg = waypoint.hold_heading_radial_deg;
			hp.holdData.hold_is_left_handed = waypoint.hold_is_left_handed;
			hp.holdData.hold_is_distance = waypoint.hold_is_distance;
			if (hp.holdData.hold_is_distance) {
				hp.holdData.hold_distance = waypoint.hold_time_or_distance;
			}
			else {
				hp.holdData.hold_time = waypoint.hold_time_or_distance;
			}
		} else {
			hp.syncFromHoldTree();
		}

		hp.setHoldSpeed(hp.holdData.speed_cstr);
		hp._setupPageWithData();
		hp.updateTmpy();
		return hp;
	},
	del: func() {
		return nil;
	},
	syncFromHoldTree: func() {
		var treeFix = getprop(htree ~ "fix");
		if (treeFix != nil and size(treeFix) > 0 and (me.waypoint == nil or me.waypoint.wp_name == nil or size(me.waypoint.wp_name) == 0)) {
			me.waypoint.wp_name = treeFix;
		}

		var radial = getprop(htree ~ "hold-radial");
		if (radial != nil) {
			me.holdData.hold_heading_radial_deg = num(radial);
		}

		var dir = getprop(htree ~ "hold-direction");
		if (dir != nil) {
			me.holdData.hold_is_left_handed = (dir == "Left" or dir == "left" or dir == "L") ? 1 : 0;
		}

		var holdTime = getprop(htree ~ "hold-time");
		if (holdTime != nil) {
			me.holdData.hold_is_distance = 0;
			me.holdData.hold_time = num(holdTime);
			me.holdData.hold_distance = me.holdData.speed_cstr * me.holdData.hold_time / 3600;
		}
	},
	syncToHoldTree: func() {
		if (me.waypoint != nil and me.waypoint.wp_name != nil) {
			setprop(htree ~ "fix", me.waypoint.wp_name);
		}
		setprop(htree ~ "hold-radial", me.holdData.hold_heading_radial_deg);
		if (me.holdData.hold_is_left_handed) {
			setprop(htree ~ "hold-direction", "Left");
		} else {
			setprop(htree ~ "hold-direction", "Right");
		}
		setprop(htree ~ "hold-time", me.holdData.hold_time);
		setprop(htree ~ "altitude", getprop("/it-autoflight/input/alt"))
	},
	_setupPageWithData: func() {
		me.title = ["HOLD", " AT ", me.waypoint.wp_name];
		me.titleColour = "wht";
		me.arrowsMatrix = [[0, 0, 0, 0, 0, 1], [0, 0, 0, 0, 0, 0]];
		me.arrowsColour = [["ack", "ack", "ack", "ack", "ack", "wht"], ["blu", "blu", "ack", "ack", "ack", "ack"]];
		return
		me.updateTmpy();
		if (getprop("/autopilot/hold/active") == 1) {
			me.R1 = ["COMPUTED ", nil, "wht"];
			me.R2 = ["DATABASE ", nil, "blu"];
			me.arrowsColour[1][0] = "wht";
			me.arrowsColour[1][1] = "blu";
			me.arrowsMatrix[1][0] = 1;
			me.arrowsMatrix[1][1] = 0;
		} else {

			# ###################
			# Do not read from hp.holdData,
			# until changes are finalized, do not touch it
			# ################

			me.R1 = ["COMPUTED ", nil, "yel"];
			me.R2 = ["DATABASE ", nil, "wht"];
			me.arrowsColour[1][0] = "yel";
			me.arrowsColour[1][1] = "wht";
			me.arrowsMatrix[1][0] = 0;
			me.arrowsMatrix[1][1] = 1;
		}

		me.L1 = [sprintf("%03.0f°", me.holdData.hold_heading_radial_deg), "INB CRS", "blu"];
		if (me.holdData.hold_is_left_handed)
			me.L2 = ["L", " TURN", "blu"];
		else
			me.L2 = ["R", " TURN", "blu"];

		var speed = me.holdData.speed_cstr;

		var holdTimeMin = 0;
		var holdDistNm = 0;

		if (me.holdData.hold_is_distance) {
			holdDistNm = me.holdData.hold_distance;
			holdTimeMin = (holdDistNm / speed) * 60;
		} else {
			holdTimeMin = me.holdData.hold_time / 60;
			holdDistNm = speed * (holdTimeMin / 60);
		}

		me.L3 = [
			sprintf("%.1f/%.1f", holdTimeMin, holdDistNm),
			"TIME/DIST",
			"blu"
		];

		me.C4 = ["LAST EXIT", nil, "wht"];
		me.C5 = ["----  ---.-", "UTC    FUEL", "wht"];
		canvas_mcdu.pageSwitch[me.computer].setBoolValue(0);
	},

	setHoldTime: func (t) {
		me.holdData.hold_is_distance = 0;
		me.holdData.hold_time = t;
		me.holdData.hold_distance = me.holdData.speed_cstr * t / 3600;
	},

	setHoldDistance: func (d) {
		me.holdData.hold_is_distance = 1;
		me.holdData.hold_distance = d;
		me.holdData.hold_time = d / me.holdData.speed_cstr * 3600;
	},

	setHoldSpeed: func (s) {
		me.holdData.speed_cstr = s;
		if (me.holdData.hold_is_distance) {
			me.holdData.hold_time = me.holdData.hold_distance / me.holdData.speed_cstr * 3600;
		}
		else {
			me.holdData.hold_distance = me.holdData.speed_cstr * me.holdData.hold_time / 3600;
		}
	},
	apply: func () {
		if (!fmgc.flightPlanController.temporaryFlag[me.computer])
			return;
		me.syncToHoldTree();
		logprint(LOG_WARN, "hold name: " ~ getprop(htree ~ "fix"));
		logprint(LOG_WARN, "hold entry: " ~ getprop(htree ~ "entry"));
		logprint(LOG_WARN, "hold radial: " ~ getprop(htree ~ "hold-radial"));
		logprint(LOG_WARN, "hold time: " ~ getprop(htree ~ "hold-time"));
		logprint(LOG_WARN, "hold direction: " ~ getprop(htree ~ "hold-direction"));
		setprop("/autopilot/hold/active", 1);
	},
	makeTmpy: func() {
		if (!fmgc.flightPlanController.temporaryFlag[me.computer]) {
			fmgc.flightPlanController.createTemporaryFlightPlan(me.computer);
		}
	},
	updateTmpy: func() {
		if (fmgc.flightPlanController.temporaryFlag[me.computer]) {
			me.L6 = [" F-PLN", " TMPY", "yel"];
			me.R6 = ["INSERT ", " TMPY", "yel"];
			me.arrowsColour[0][5] = "yel";
			me.titleColour = "yel";
			canvas_mcdu.pageSwitch[me.computer].setBoolValue(0);
		} else {
			me.L6 = [" RETURN", nil, "wht"];
			if (getprop("/autopilot/hold/active") == 1) {
					me.R6 = ["IMM ", "EXIT", "ack"];
			} else {
					me.R6 = [nil, nil, "ack"];
			}
			me.arrowsColour[0][5] = "wht";
			me.titleColour = "wht";
			canvas_mcdu.pageSwitch[me.computer].setBoolValue(0);
		}
	},
	startEditing: func() {
		if (!fmgc.flightPlanController.temporaryFlag[me.computer]) {
			me.makeTmpy();
		}
		me.updateTmpy();
	},
	pushbuttonLeft: func(index) {
		me.scratchpad = mcdu_scratchpad.scratchpads[me.computer].scratchpad;
		if (index == 1) {
			var crs = num(me.scratchpad);
			if (crs != nil and crs >= 0 and crs <= 360) {
				me.startEditing();
				me.holdData.hold_heading_radial_deg = num(me.scratchpad);
				mcdu_scratchpad.scratchpads[me.computer].empty();
				me._setupPageWithData();
			} else {
				mcdu_message(me.computer, "NOT ALLOWED");
			}
		} else if (index == 2) {
			if (me.scratchpad == "L") {
				me.startEditing();
				me.holdData.hold_is_left_handed = 1;
				mcdu_scratchpad.scratchpads[me.computer].empty();
				me._setupPageWithData();
			} elsif (me.scratchpad == "R") {
				me.startEditing();
				me.holdData.hold_is_left_handed = 0;
				mcdu_scratchpad.scratchpads[me.computer].empty();
				me._setupPageWithData();
			} else {
				mcdu_message(me.computer, "NOT ALLOWED");
			}
		} elsif (index == 3) {
			if (num(me.scratchpad) != nil) {
				me.startEditing();
				var value = num(me.scratchpad);

				if (me.holdData.hold_is_distance) {
					me.setHoldDistance(value);
				} else {
					me.setHoldTime(value * 60); # convert minutes -> seconds
				}

				mcdu_scratchpad.scratchpads[me.computer].empty();
				me._setupPageWithData();
			} else {
				mcdu_message(me.computer, "NOT ALLOWED");
			}
		} else {
			mcdu_message(me.computer, "NOT ALLOWED");
		}
	},
	pushbuttonRight: func(index) {
		me.scratchpad = mcdu_scratchpad.scratchpads[me.computer].scratchpad;
		if (size(me.scratchpad) != 0) {
			mcdu_message(me.computer, "NOT ALLOWED");
		} else {
			if (index == 6) {
				if(getprop("/autopilot/hold/active") == 1){
					setprop("/autopilot/hold/active", 0);
				} else {
					if (fmgc.flightPlanController.temporaryFlag[me.computer]) {
						me.apply();
						fmgc.flightPlanController.flightPlanChanged(me.computer);
						setprop("/MCDU[" ~ me.computer ~ "]/page", "F-PLNA");
					} else {
						mcdu_message(me.computer, "NOT ALLOWED");
					}
				}
			} else {
				mcdu_message(me.computer, "NOT ALLOWED");
			}
		}
	},
};
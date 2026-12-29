//              ---- engine.d ----
// this source code (making up part of the devmgr engine)
// is copyright 2007 Scott Parlane, ALL RIGHTS RESERVED
// this code is covered by the BGL (BFOS Global License)

module engine;

import core.stdc.stdio : printf;
import devmgr_classes : devmgr_system, namedClass;
import devmgr_mesgs;
import driver : driver;
import os.cap : cap_destroy;
import os.ipc;

/// A program that uses drivers (console, ...). auth gave it a cap to talk to us
class engine
{
	const uint id; // id assigned by DevMgr
	IPC ipc; // how to contact (null: it has gone)
	const uint user; // whose it is (0: it's part of the system)
	const uint rights; // what they're allowed to do (AUTH_RIGHT_*)
	private devmgr_find_class[] wanted; // what it's waiting for a driver for

	this(uint id, IPC ipc, uint user, uint rights)
	{
		this.id = id;
		this.ipc = ipc;
		this.user = user;
		this.rights = rights;
		// Tell it who it is
		auto dae = packet!devmgr_add_engine(DEVMGR_ADD_ENGINE);
		dae.id = id;
		send(dae);
	}

	/// It has ended
	void gone()
	{
		cap_destroy(ipc.cap);
		ipc = null;
		wanted = null;
		foreach (d; devmgr_system.drivers)
			d.userGone(this);
	}

	/// A driver that it had won't be back
	void lost(const driver d)
	{
		auto ddl = packet!devmgr_driver_lost(DEVMGR_DRIVER_LOST);
		ddl.driver = d.id;
		send(ddl);
	}

	/// It wants a driver: give it one, or remember that (if it says to wait). Users' programs can't have
	/// any: a disk's driver doesn't know who can read what
	void want(ref const devmgr_find_class defc)
	{
		if (user == 0 && give(defc))
			return;
		devmgr_find_class answer = defc;
		if (user == 0 && defc.wait)
			wanted ~= answer;
		else
			send(answer);
	}

	/// There's a new driver: it might be waiting for that
	void offer()
	{
		foreach (i, ref w; wanted)
			if (give(w))
			{
				wanted = wanted[0 .. i] ~ wanted[i + 1 .. $];
				return;
			}
	}

	private bool give(ref const devmgr_find_class defc)
	{
		devmgr_find_class answer = defc;
		auto c = namedClass(nameIn(defc.classname));
		return c !is null && c.giveFirstDriver(this, answer);
	}

	/// Send it a packet, and caps
	void send(T)(ref T p, const cap_id[] caps = null)
	{
		if (ipc is null || !ipc.send((&p)[0 .. 1], caps))
			printf("DevMgr: Couldn't talk to engine %u\n", id);
	}
}

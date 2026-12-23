//              ---- engine.d ----
// this source code (making up part of the devmgr engine)
// is copyright 2007 ScottNZ LTD, ALL RIGHTS RESERVED
// this code is covered by the BGL (BFOS Global License)

module engine;

import core.stdc.stdio : printf;
import devmgr_classes : namedClass;
import devmgr_mesgs;
import os.ipc;

/// A program that uses drivers (console, ...). auth gave it a cap to talk to us
class engine
{
	const uint id; // id assigned by DevMgr
	IPC ipc; // how to contact
	private devmgr_find_class[] wanted; // what it's waiting for a driver for

	this(uint id, IPC ipc)
	{
		this.id = id;
		this.ipc = ipc;
		// Tell it who it is
		auto dae = packet!devmgr_add_engine(DEVMGR_ADD_ENGINE);
		dae.id = id;
		send(dae);
	}

	/// It wants a driver: give it one, or remember that (if it says to wait)
	void want(ref const devmgr_find_class defc)
	{
		if (give(defc))
			return;
		devmgr_find_class answer = defc;
		if (defc.wait)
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
		if (!ipc.send((&p)[0 .. 1], caps))
			printf("DevMgr: Couldn't talk to engine %u\n", id);
	}
}

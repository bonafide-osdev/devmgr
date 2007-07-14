//              ---- engine.d ----
// this source code (making up part of the devmgr engine)
// is copyright 2007 ScottNZ LTD, ALL RIGHTS RESERVED
// this code is covered by the BGL (BFOS Global License)

module engine;

import core.stdc.stdio : printf;
import devmgr_mesgs;
import os.ipc;

/// A program that uses drivers (console, ...). auth gave it a cap to talk to us
class engine
{
	const uint id; // id assigned by DevMgr
	IPC ipc; // how to contact

	this(uint id, IPC ipc)
	{
		this.id = id;
		this.ipc = ipc;
		// Tell it who it is
		auto dae = packet!devmgr_add_engine(DEVMGR_ADD_ENGINE);
		dae.id = id;
		send(dae);
	}

	/// Send it a packet, and caps
	void send(T)(ref T p, const cap_id[] caps = null)
	{
		if (!ipc.send((&p)[0 .. 1], caps))
			printf("DevMgr: Couldn't talk to engine %u\n", id);
	}
}

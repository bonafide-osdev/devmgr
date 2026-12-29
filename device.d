//              ---- device.d ----
// this source code (making up part of the devmgr engine)
// is copyright 2006-2007 Scott Parlane, ALL RIGHTS RESERVED
// this code is covered by the BGL (BFOS Global License)

module device;

import bus : bus;
import classname : classname;
import core.stdc.stdio : printf;
import devmgr_classes;
import devmgr_mesgs;
import driver : driver;
import os.cap;

class device
{
	const uint id; // id assigned by DevMgr
	bus Bus; // which bus is this device on ? (pci, usb, firewire, isa [yuk]). null: it isn't
	const uint busid; // id assigned by the bus driver (or its own, if it isn't on one)
	classname dev; // what class is this device , ie "audio, video, hid"
	classname sub; // more descriptive nature of this device
	driver driv; // which driver is it ?
	uint drivid; // the driver's id for it (its place in the driver's devs, from 1)
	uint venid; // Vendors id (0: its bus hasn't said yet)
	uint devid; // Device id
	uint sort; // its class, subclass and interface, as its bus has them
	bool sorted; // (has the bus said ?)
	bool active; // is this device active ? (ie not powered down, suspended, etc)
	bool exists = true; // is this device here ? (ie not disconnected)
	bool connected; // is there something using device already ?
	driver keeper; // its driver has ended, and this is for when it's back. (Nothing else can have it)
	bool stopping; // its bus is stopping it, before that
	driver[] writesTo; // drivers that have ended, whose memory it could write to until it's reset
	bool found = true; // (false: its bus's driver has been started again, and hasn't found it yet)
	bool needsBus; // its driver talks to its bus's
	private bool connecting; // its driver wants to talk to its bus's, when that's back
	private devmgr_bus_get_info[] asked; // what its bus hasn't answered yet

	this(uint id, bus Bus, uint busid, bool active)
	{
		this.id = id;
		this.Bus = Bus;
		this.busid = busid;
		this.active = active;
	}

	/// One that isn't on a bus, which its driver told us about
	this(uint id, driver d, uint Did)
	{
		this(id, null, Did, true);
		sub = d.devclass;
	}

	/// And it's there now
	void driverHas(driver d, uint drivid)
	{
		driv = d;
		this.drivid = drivid;
		keeper = null;
		exists = connected = true;
	}

	/// How packets say which bus it's on
	devmgr_bus_ids busIds() const
	{
		return devmgr_bus_ids(Bus.id, Bus.driv.id, Bus.Did);
	}

	/// Ask its bus's driver what it is
	bool askInfo(devmgr_info_type what, ulong extra = 0)
	{
		if (Bus is null)
			return false; // (its driver knows more than we do)
		auto dbgi = packet!devmgr_bus_get_info(DEVMGR_BUS_GET_INFO);
		dbgi.id = busIds;
		dbgi.DMid = id;
		dbgi.Did = busid;
		dbgi.dit = what;
		dbgi.info.extra = extra;
		asked ~= dbgi;
		return !Bus.here || Bus.driv.ipc.send((&dbgi)[0 .. 1]); // (see askAgain)
	}

	/// Its bus's driver has been started again, and has found it: the last one can't answer
	void askAgain()
	{
		found = true;
		if (connecting)
			connectToBus();
		foreach (ref dbgi; asked)
			Bus.driv.send(dbgi);
	}

	/// Was this asked ? (It isn't waiting for it after this)
	private bool answered(ref const devmgr_bus_get_info dbgi)
	{
		foreach (i, ref a; asked)
			if (a.dit == dbgi.dit && (a.dit != devmgr_info_type.cust || a.info.extra == dbgi.info.extra))
			{
				asked = asked[0 .. i] ~ asked[i + 1 .. $];
				return true;
			}
		return false;
	}

	/// Its driver wants to talk to its bus's driver: give each a cap for the other
	void connectToBus()
	{
		needsBus = true;
		connecting = Bus !is null && (!Bus.here || !found);
		if (connecting || Bus is null || driv is null)
			return; // (see askAgain)
		cap_id[2] caps; // (our driver's, and the bus's)
		if (Bus.driv.ipc is null || !create_cap(Bus.driv.ipc.cap, caps.ptr))
		{
			connecting = true; // (it's ended, and we'll hear about that soon)
			return;
		}
		auto dbc = packet!devmgr_bus_connect(DEVMGR_BUS_CONNECT);
		dbc.id = busIds;
		dbc.Did = busid;
		dbc.cap = caps[1];
		Bus.driv.send(dbc); // (before its driver can say anything)
		auto ddc = packet!devmgr_device_connect(DEVMGR_DEVICE_CONNECT);
		ddc.id.DMD = driv.id;
		ddc.Did = drivid;
		driv.send(ddc, caps[0 .. 1]);
	}

	/// It's been reset (or it's gone), so it can't be using the memory of a driver that's ended
	void wasReset()
	{
		driver[] were = writesTo;
		writesTo = null;
		foreach (d; were)
			d.memoryUnused();
	}

	/// It's been unplugged
	void remove()
	{
		printf("DevMgr: device %u is gone\n", id);
		exists = false;
		connected = connecting = stopping = sorted = false;
		venid = 0; // (so that nothing wants it)
		asked = null;
		if (driv !is null)
			driv.deviceGone(this);
		driv = null;
		driver waiting = keeper;
		keeper = null;
		wasReset();
		if (waiting !is null) // (it's not needed for that to start again)
			waiting.deviceStopped();
	}

	/// Its driver has ended. It could still be using that driver's memory, so its bus has to stop it
	/// before anything else gets that
	void driverGone()
	{
		keeper = driv;
		connected = false;
		if (Bus is null) // (only its driver knew about it)
		{
			exists = false;
			return;
		}
		driv = null;
		// What that asked doesn't matter now. (The bus could have answered already. It does things in order, so
		// that comes before this)
		devmgr_bus_get_info[] ours;
		foreach (ref a; asked)
			if (a.dit == devmgr_info_type.vendev || (a.dit == devmgr_info_type.sort && !sorted))
				ours ~= a;
		asked = ours;
		stopping = true;
		askInfo(devmgr_info_type.off);
	}

	/// Its driver won't be back: is it for any other ?
	void release()
	{
		keeper = null;
		if (Bus is null || !exists || connected || venid == 0)
			return;
		foreach (d; devmgr_system.drivers)
			if (d.likes(this) && d.connectTo(this))
				return;
		if (sorted)
			giveBySort();
	}

	/// The answer
	void setInfo(ref const devmgr_bus_get_info dbgi)
	{
		if (!answered(dbgi))
			return;
		switch (dbgi.dit)
		{
			case devmgr_info_type.off:
				stopping = false;
				if (keeper is null)
					break;
				bool known;
				foreach (d; writesTo)
					known = known || d is keeper;
				if (dbgi.info.start != 0 && !known)
					writesTo ~= keeper;
				keeper.deviceStopped();
				break;
			case devmgr_info_type.vendev:
				venid = cast(uint)dbgi.info.start;
				devid = cast(uint)dbgi.info.length;
				printf("DevMgr: 0x%x on '%.*s' (id %u) is %x from %x\n", busid, cast(int)Bus.name.length, Bus.name.ptr, id, devid, venid);
				foreach (d; devmgr_system.drivers)
					if (d.likes(this) && d.connectTo(this))
						break;
				break;
			case devmgr_info_type.sort:
				if (sorted)
				{
					if (driv !is null) // (it's the driver that asked, this time)
						driv.sendInfo(this, dbgi.dit, dbgi.info);
					break;
				}
				sort = cast(uint)dbgi.info.start;
				sorted = true;
				giveBySort();
				break;
			case devmgr_info_type.io:
			case devmgr_info_type.irq:
			case devmgr_info_type.mem:
			case devmgr_info_type.cust:
				if (driv !is null) // (that's who asked)
					driv.sendInfo(this, dbgi.dit, dbgi.info);
				break;
			default:
				printf("DevMgr: Didnt ask for %u\n", dbgi.dit);
				break;
		}
	}

	/// If no driver knows its ids, is there one for this sort of device ? The one that's the most
	/// particular about it is the best.
	/// TODO: one that knows its ids could still be starting. It won't get it then, as nothing's taken from
	/// a driver that has it
	private void giveBySort()
	{
		if (connected || keeper !is null)
			return;
		driver best;
		int most;
		foreach (d; devmgr_system.drivers)
		{
			const bits = d.likesSort(this);
			if (bits > most)
			{
				best = d;
				most = bits;
			}
		}
		if (best !is null)
			best.connectTo(this);
	}

	/// Give it to a driver, if nothing has it
	bool connectTo(driver d, uint Did)
	{
		if (!exists || connected || stopping || (keeper !is null && keeper !is d))
			return false;
		connected = true;
		keeper = null;
		driv = d;
		drivid = Did;
		return true;
	}
}

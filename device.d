//              ---- device.d ----
// this source code (making up part of the devmgr engine)
// is copyright 2006-2007 ScottNZ LTD, ALL RIGHTS RESERVED
// this code is covered by the BGL (BFOS Global License)

module device;

import bus : bus;
import classname : classname;
import core.stdc.stdio : printf;
import devmgr_classes;
import devmgr_mesgs;
import driver : driver;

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
	bool locked; // is this device locked (either due to driver reset, or connection lock)

	this(uint id, bus Bus, uint busid, bool active)
	{
		this.id = id;
		this.Bus = Bus;
		this.busid = busid;
		this.active = active;
	}

	/// One that isn't on a bus, which its driver told us about
	this(uint id, driver d, uint Did, uint drivid)
	{
		this(id, null, Did, true);
		driv = d;
		this.drivid = drivid;
		sub = d.devclass;
		connected = true;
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
		return Bus.driv.ipc.send((&dbgi)[0 .. 1]);
	}

	/// The answer
	void setInfo(ref const devmgr_bus_get_info dbgi)
	{
		switch (dbgi.dit)
		{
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
	/// a driver that has it (and the same goes for one that's restarted)
	private void giveBySort()
	{
		if (connected || locked)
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
		if (connected || locked)
			return false;
		connected = true;
		driv = d;
		drivid = Did;
		return true;
	}
}

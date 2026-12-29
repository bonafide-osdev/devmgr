//              ---- driver.d ----
// this source code (making up part of the devmgr engine)
// is copyright 2007 Scott Parlane, ALL RIGHTS RESERVED
// this code is covered by the BGL (BFOS Global License)

module driver;

import classname : classname;
import core.stdc.stdio : printf;
import devmgr_classes;
import devmgr_mesgs;
import core.sys.bfos.os : get_time;
import os.cap;
import os.ipc;

/// A device that a driver can drive
struct dv
{
	uint vend;
	uint dev;
}

/// A sort of device that a driver can drive, whoever made it
struct dsort
{
	string bus; // the name of the sort of bus that it's on
	uint value; // class, subclass and interface
	uint mask; // which bits of that matter
}

// One that's restarted more than this often in this long (in 100ths of a second) isn't going to work
private enum MAX_RESTARTS = 5;
private enum RESTARTS_IN = 6000;

/// A driver, which loader told us about. If it ends, loader can start it again, and it's still this one
class driver
{
	const uint id; // id assigned by DevMgr
	const string file; // what loader calls it
	IPC ipc; // how to contact (null: it has ended)
	string name; // what it calls itself
	devmgr_driver_state state = devmgr_driver_state.running;
	uint restarts; // how many times it has been started again
	private ulong[] recent; // when, lately
	private bool wished; // someone asked for it, so that doesn't count
	private engine user; // who has it
	TYPE type; // what it's a driver for
	classname devclass; // which class of devices (or part of one: subtype)
	device[] devs; // its devices (its id for each is a place in this, from 1. null: it's been unplugged)
	private bool hadDevice; // has it ever had one ?
	dv[] wanted; // what it can drive
	dsort[] sorts; // and whatever's one of these
	bool engcon; // does an engine have it ?

	this(uint id, IPC ipc, string name)
	{
		this.id = id;
		this.ipc = ipc;
		this.file = this.name = name;
	}

	/// loader has started it again
	void isBack(IPC ipc)
	{
		this.ipc = ipc;
		state = devmgr_driver_state.running;
		restarts++;
	}

	/// It has ended. Keep its devices for it, if it had any
	void ended()
	{
		printf("DevMgr: '%.*s' has ended\n", cast(int)name.length, name.ptr);
		cap_destroy(ipc.cap);
		ipc = null;
		state = devmgr_driver_state.starting;
		foreach (d; devs)
			hadDevice = hadDevice || d is null; // (another could be plugged in)
		devs = null;
		wanted = null;
		sorts = null;
		engcon = false;
		foreach (b; devmgr_system.buses)
			if (b.driv is this)
				b.here = false;
		foreach (d; devmgr_system.devices)
		{
			if (d.Bus !is null && d.Bus.driv is this)
				d.found = false;
			if (d.driv is this)
				d.driverGone();
		}
		deviceStopped();
	}

	/// The bus has stopped one of its devices. Once that's all of them, it can start again
	void deviceStopped()
	{
		bool useful = hadDevice; // (if it isn't, it didn't find anything to do)
		foreach (d; devmgr_system.devices)
			if (d.keeper is this)
			{
				if (d.stopping)
					return;
				useful = true;
			}
		foreach (b; devmgr_system.buses)
			useful = useful || b.driv is this;
		if (state != devmgr_driver_state.starting)
			return;
		if (!useful && !wished)
			stop(devmgr_driver_state.ended);
		else if (!wished && tooOften())
			failed();
		else
			start();
	}

	private bool tooOften()
	{
		ulong now;
		get_time(&now);
		ulong[] still;
		foreach (time; recent)
			if (now - time < RESTARTS_IN)
				still ~= time;
		recent = still ~ now;
		return recent.length > MAX_RESTARTS;
	}

	private void start()
	{
		printf("DevMgr: starting '%.*s' again\n", cast(int)name.length, name.ptr);
		wished = false;
		state = devmgr_driver_state.starting;
		if (!tellLoader(devmgr_over.again))
			return failed();
		memoryUnused();
	}

	/// If none of the devices can be using the memory of the ones that have ended, anything can have it
	void memoryUnused()
	{
		foreach (d; devmgr_system.devices)
			foreach (w; d.writesTo)
				if (w is this)
					return;
		tellLoader(devmgr_over.unused);
	}

	/// It won't be back, unless someone asks
	void failed()
	{
		printf("DevMgr: '%.*s' won't work, so it isn't started again\n", cast(int)name.length, name.ptr);
		stop(devmgr_driver_state.failed);
	}

	private void stop(devmgr_driver_state how)
	{
		state = how;
		wished = false;
		tellLoader(devmgr_over.forget);
		memoryUnused();
		if (user !is null)
			user.lost(this);
		user = null;
		foreach (d; devmgr_system.devices)
		{
			if (d.exists && d.needsBus && d.Bus !is null && d.Bus.driv is this)
				d.remove(); // (its driver can't do anything without this)
			if (d.keeper is this)
				d.release();
		}
	}

	/// One of its devices has been unplugged
	void deviceGone(const device d)
	{
		auto ddg = packet!devmgr_device_connect(DEVMGR_DEVICE_GONE);
		ddg.id.DMD = id;
		ddg.Did = d.drivid;
		if (d.drivid > 0 && d.drivid <= devs.length)
			devs[d.drivid - 1] = null;
		send(ddg);
	}

	private uint deviceCount() const
	{
		uint count;
		foreach (d; devs)
			if (d !is null)
				count++;
		return count;
	}

	/// Someone wants it restarted
	void restart()
	{
		if (state == devmgr_driver_state.starting)
			return; // (it's happening already)
		recent = null;
		wished = true;
		if (state == devmgr_driver_state.running)
			tellLoader(devmgr_over.end); // (and we're told when it has)
		else
			start();
	}

	private bool tellLoader(devmgr_over what)
	{
		auto ddo = packet!devmgr_driver_over(DEVMGR_DRIVER_OVER);
		ddo.what = what;
		setName(ddo.name, file);
		return loader !is null && loader.send((&ddo)[0 .. 1]);
	}

	/// The engine that has it has gone
	void userGone(const engine e)
	{
		if (user is e)
			user = null;
	}

	/// Is this what someone calls it ? ("e1000", for either)
	bool isCalled(string what) const
	{
		return what == file || what ~ ".bin" == file || what == name;
	}

	void describe(ref devmgr_driver_about about) const
	{
		about.state = state;
		about.devices = deviceCount();
		about.restarts = restarts;
		setName(about.file, file);
		setName(about.name, name);
		if (devclass !is null)
			setName(about.classname, devclass.name);
	}

	/// The driver has said what it is. (subclass is null if it's for all of the class)
	void setInfo(string name, string className, string subclass)
	{
		this.name = name;
		if (devclass !is null)
			return; // (it's already in a class)
		devclass = findClass(className);
		type = TYPE.type;
		if (subclass !is null)
		{
			devclass = findClass(subclass, devclass);
			type = TYPE.subtype;
		}
		devclass.addDriver(this);
	}

	/// It can drive this sort of device: give it those that nothing else has
	void lookFor(dv l)
	{
		printf("DevMgr: '%.*s' is looking for %x by %x\n", cast(int)name.length, name.ptr, l.dev, l.vend);
		wanted ~= l;
		foreach (d; devmgr_system.devices)
			if (likes(d))
				connectTo(d);
	}

	/// It can drive all of this sort: give it those that nothing else has
	void lookForSort(dsort s)
	{
		printf("DevMgr: '%.*s' is looking for class %06x on '%.*s'\n", cast(int)name.length, name.ptr, s.value, cast(int)s.bus.length, s.bus.ptr);
		sorts ~= s;
		foreach (d; devmgr_system.devices)
			if (likesSort(d) > 0)
				connectTo(d);
	}

	/// How many bits of this device's class does it care about ? 0: it isn't for this sort
	int likesSort(const device d) const
	{
		int most;
		if (d.Bus is null || !d.sorted)
			return 0;
		foreach (s; sorts)
		{
			if (s.bus != d.Bus.name || ((d.sort ^ s.value) & s.mask) != 0)
				continue;
			int bits;
			for (uint m = s.mask; m != 0; m &= m - 1)
				bits++;
			if (bits > most)
				most = bits;
		}
		return most;
	}

	/// Can it drive this ?
	bool likes(const device d) const
	{
		foreach (l; wanted)
			if (l.vend == d.venid && l.dev == d.devid)
				return true;
		return false;
	}

	/// Give it a device, and tell it. false: something else has it
	bool connectTo(device d)
	{
		const Did = cast(uint)devs.length + 1;
		if (!d.connectTo(this, Did))
			return false;
		devs ~= d;
		printf("DevMgr: device %u goes to '%.*s'\n", d.id, cast(int)name.length, name.ptr);
		auto ddfd = packet!devmgr_driver_find_device(DEVMGR_DRIVER_FIND_DEVICE);
		ddfd.id.DMD = id;
		ddfd.vend = d.venid;
		ddfd.dev = d.devid;
		ddfd.Did = Did;
		send(ddfd);
		foreach (e; devmgr_system.engines)
			e.offer();
		return true;
	}

	/// The answer to something that it asked about a device
	void sendInfo(const device d, devmgr_info_type what, ref const devmgr_bus_get_info_part info)
	{
		auto ddgi = packet!devmgr_device_get_info(DEVMGR_DEVICE_GET_INFO);
		ddgi.id.DMD = id;
		ddgi.Did = d.drivid;
		ddgi.dit = what;
		ddgi.info = info;
		send(ddgi);
	}

	/// Give it to an engine, and tell both of them. false: another one has it, or it
	/// has no devices yet. (While it's telling us about one, it only wants our answer:
	/// it wouldn't notice that an engine has it)
	bool engineConnect(engine e, ref devmgr_find_class answer)
	{
		if (engcon || ipc is null || devs.length == 0)
			return false;
		cap_id[2] caps; // (the engine's, and the driver's)
		if (!create_cap(ipc.cap, caps.ptr))
		{
			printf("DevMgr: Couldn't make a cap for '%.*s'\n", cast(int)name.length, name.ptr);
			return false;
		}
		engcon = true;
		printf("DevMgr: '%.*s' goes to engine %u\n", cast(int)name.length, name.ptr, e.id);
		auto ddec = packet!devmgr_driver_engine_connect(DEVMGR_DRIVER_ENGINE_CONNECT);
		ddec.cap = caps[1];
		send(ddec);
		answer.driver = id;
		user = e;
		e.send(answer, caps[0 .. 1]);
		return true;
	}

	/// Send it a packet, and caps
	void send(T)(ref T p, const cap_id[] caps = null)
	{
		if (ipc is null || !ipc.send((&p)[0 .. 1], caps))
			printf("DevMgr: Couldn't talk to %.*s\n", cast(int)name.length, name.ptr);
	}
}

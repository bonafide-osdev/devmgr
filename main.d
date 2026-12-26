//              ---- main.d ----
// this source code (making up part of the devmgr engine)
// is copyright 2006-2007 ScottNZ LTD, ALL RIGHTS RESERVED
// this code is covered by the BGL (BFOS Global License)

// we have serveral jobs but mostly
// we know all the device drivers
// we know all the devices

// this means we can:
//	provide hotplugging
//	share resources (with the auth engines help)
//	hand devices back in the (un)likely event of a driver failure

module main;

import core.stdc.stdio : printf;
import core.sys.bfos.os : set_description;
import devmgr_classes;
import devmgr_mesgs;
import os.ipc;

/// loader has told us about a driver, with a cap for it
void addDriver(ref const devmgr_add_driver dad, cap_id cap)
{
	string name = nameIn(dad.name);
	if (cap.id == 0 || name is null)
	{
		printf("DevMgr: bad driver\n");
		return;
	}
	auto d = new driver(cast(uint)devmgr_system.drivers.length + 1, new IPC(cap), name);
	devmgr_system.drivers ~= d;
	printf("DevMgr: We got a packet about %s, cap = 0x%x, id = %u\n", dad.name.ptr, cap.id, d.id);
	// Tell it who it is, and who we are
	auto answer = packet!devmgr_add_driver(DEVMGR_ADD_DRIVER);
	answer.id = d.id;
	answer.name = dad.name;
	d.send(answer);
}

/// The driver with this id, if that's who sent the packet
driver sender(uint id, cap_id from)
{
	driver d = devmgr_system.drivers.find(id);
	return d !is null && d.ipc.cap == from ? d : null;
}

/// A driver has a bus
void addBus(ref const devmgr_add_bus dab, cap_id from)
{
	driver d = sender(dab.id.DMD, from);
	string name = nameIn(dab.name);
	if (d is null || name is null)
	{
		printf("DevMgr: bad bus\n");
		return;
	}
	auto b = new bus(cast(uint)devmgr_system.buses.length + 1, dab.id.D, name, d);
	devmgr_system.buses ~= b;
	d.type = TYPE.bus;
	printf("DevMgr: we have a new bus driver for '%s', cap = 0x%x, ids = %u and %u\n", dab.name.ptr, from.id, b.id, d.id);
	devmgr_add_bus answer = dab;
	answer.id.DMB = b.id;
	d.send(answer);
}

/// The bus that a packet's about, if it's one of the sender's
bus busOf(ref const devmgr_bus_ids id, cap_id from)
{
	driver d = sender(id.DMD, from);
	bus b = devmgr_system.buses.find(id.DMB);
	return d !is null && b !is null && b.driv is d ? b : null;
}

/// A bus has a device
void addDevice(ref const devmgr_bus_add_device dbad, cap_id from)
{
	bus b = busOf(dbad.id, from);
	if (b is null)
	{
		printf("DevMgr: bad device\n");
		return;
	}
	foreach (other; devmgr_system.devices)
		if (other.Bus is b && other.busid == dbad.Did)
		{
			// (the driver for it would need to know about this)
			printf("DevMgr: warning ignoring bus add device for existing device !!!!\n");
			return;
		}
	auto dev = new device(cast(uint)devmgr_system.devices.length + 1, b, dbad.Did, (dbad.status & DEVICE_ACTIVE) != 0);
	devmgr_system.devices ~= dev;
	printf("DevMgr: completed adding device (0x%x) given id %u\n", dbad.Did, dev.id);
	devmgr_bus_add_device answer = dbad;
	answer.DMid = dev.id;
	b.driv.send(answer);
	// (its ids come first, and are enough for a driver that knows them: not all buses have classes)
	if (!dev.askInfo(devmgr_info_type.vendev) || !dev.askInfo(devmgr_info_type.sort))
		printf("DevMgr: Couldn't ask what it is\n");
}

/// A bus has said something about a device
void gotInfo(ref const devmgr_bus_get_info dbgi, cap_id from)
{
	bus b = busOf(dbgi.id, from);
	device dev = devmgr_system.devices.find(dbgi.DMid);
	if (b is null || dev is null || dev.Bus !is b || dev.busid != dbgi.Did)
	{
		printf("DevMgr: bad info\n");
		return;
	}
	dev.setInfo(dbgi);
}

/// A driver has said what it's called, and what it's for
void setInfo(ref const devmgr_driver_set_info ddsi, cap_id from)
{
	driver d = sender(ddsi.id.DMD, from);
	string name = nameIn(ddsi.name);
	string className = nameIn(ddsi.classname);
	string subclass = ddsi.subclass ? nameIn(ddsi.subclassname) : null;
	if (d is null || name is null || className is null || (ddsi.subclass && subclass is null))
	{
		printf("DevMgr: bad driver info\n");
		return;
	}
	d.setInfo(name, className, subclass);
	printf("DevMgr: driver %u is '%s', for %s%s%s\n", d.id, ddsi.name.ptr, ddsi.classname.ptr, ddsi.subclass ? "/".ptr : "".ptr, ddsi.subclass ? ddsi.subclassname.ptr : "".ptr);
}

/// A driver has said what it can drive
void findDevice(ref const devmgr_driver_find_device ddfd, cap_id from)
{
	if (driver d = sender(ddfd.id.DMD, from))
		d.lookFor(dv(ddfd.vend, ddfd.dev));
	else
		printf("DevMgr: bad driver to find a device for\n");
}

/// A driver has said which sort of device it can drive
void findSort(ref const devmgr_driver_find_class ddfc, cap_id from)
{
	driver d = sender(ddfc.id.DMD, from);
	string bus = nameIn(ddfc.bus);
	if (d is null || bus is null)
		printf("DevMgr: bad driver to find a class for\n");
	else
		d.lookForSort(dsort(bus, ddfc.sort, ddfc.mask));
}

/// Who can add engines: the first to say it's auth
__gshared cap_id auth;

/// auth has given a program a cap to talk to us
void addEngine(ref const auth_service_cap asc, cap_id from)
{
	if (auth.id == 0 || from != auth || asc.cap.id == 0)
	{
		printf("DevMgr: bad engine\n");
		return;
	}
	const id = cast(uint)devmgr_system.engines.length + 1;
	printf("DevMgr: we have a new engine, cap = 0x%x, id = %u\n", asc.cap.id, id);
	devmgr_system.engines ~= new engine(id, new IPC(asc.cap));
}

/// An engine wants a driver
void findForEngine(ref const devmgr_find_class defc, cap_id from)
{
	engine e = devmgr_system.engines.find(defc.id);
	if (e is null || e.ipc.cap != from)
	{
		printf("DevMgr: bad engine to find a driver for\n");
		return;
	}
	e.want(defc);
}

/// A driver has a device that isn't on a bus
void addOwnDevice(ref const devmgr_driver_add_device ddad, cap_id from)
{
	driver d = sender(ddad.id.DMD, from);
	if (d is null)
	{
		printf("DevMgr: bad device\n");
		return;
	}
	auto dev = new device(cast(uint)devmgr_system.devices.length + 1, d, ddad.Did, cast(uint)d.devs.length + 1);
	devmgr_system.devices ~= dev;
	d.devs ~= dev;
	printf("DevMgr: '%.*s' has a device of its own (0x%x) given id %u\n", cast(int)d.name.length, d.name.ptr, ddad.Did, dev.id);
	devmgr_driver_add_device answer = ddad;
	answer.DMid = dev.id;
	d.send(answer);
	foreach (e; devmgr_system.engines)
		e.offer();
}

/// A driver wants to know something about one of its devices: its bus knows
void getInfo(ref const devmgr_device_get_info ddgi, cap_id from)
{
	driver d = sender(ddgi.id.DMD, from);
	device dev = d is null ? null : d.devs.find(ddgi.Did);
	if (dev is null)
		printf("DevMgr: bad device to ask about\n");
	else if (!dev.askInfo(ddgi.dit, ddgi.info.extra))
		printf("DevMgr: Couldn't ask about it\n");
}

/// Deal with a message, who it's from, and the caps that came with it
void doPacket(cap_id from, void[] message, const cap_id[] caps)
{
	const type = message.length >= devmgr_packet.sizeof ? (cast(devmgr_packet*)message.ptr).type : 0;
	switch (type)
	{
		case DEVMGR_ADD_DRIVER:
			if (auto dad = packetIn!devmgr_add_driver(message))
				return addDriver(*dad, caps[0]);
			break;
		case DEVMGR_ADD_BUS:
			if (auto dab = packetIn!devmgr_add_bus(message))
				return addBus(*dab, from);
			break;
		case DEVMGR_BUS_ADD_DEVICE:
			if (auto dbad = packetIn!devmgr_bus_add_device(message))
				return addDevice(*dbad, from);
			break;
		case DEVMGR_BUS_GET_INFO:
			if (auto dbgi = packetIn!devmgr_bus_get_info(message))
				return gotInfo(*dbgi, from);
			break;
		case DEVMGR_DRIVER_SET_INFO:
			if (auto ddsi = packetIn!devmgr_driver_set_info(message))
				return setInfo(*ddsi, from);
			break;
		case DEVMGR_DRIVER_FIND_DEVICE:
			if (auto ddfd = packetIn!devmgr_driver_find_device(message))
				return findDevice(*ddfd, from);
			break;
		case DEVMGR_DRIVER_FIND_CLASS:
			if (auto ddfc = packetIn!devmgr_driver_find_class(message))
				return findSort(*ddfc, from);
			break;
		case DEVMGR_DEVICE_GET_INFO:
			if (auto ddgi = packetIn!devmgr_device_get_info(message))
				return getInfo(*ddgi, from);
			break;
		case DEVMGR_DRIVER_ADD_DEVICE:
			if (auto ddad = packetIn!devmgr_driver_add_device(message))
				return addOwnDevice(*ddad, from);
			break;
		case AUTH_ADD_SERV:
			if (auth.id == 0)
				auth = from;
			return;
		case AUTH_SERVICE_CAP:
			if (auto asc = packetIn!auth_service_cap(message))
				return addEngine(*asc, from);
			break;
		case DEVMGR_ENGINE_FIND_CLASS:
			if (auto defc = packetIn!devmgr_find_class(message))
				return findForEngine(*defc, from);
			break;
		default:
			printf("DevMgr: Packet is about 0x%x, from 0x%x, first cap = 0x%x\n", type, from.id, caps[0].id);
			return;
	}
	printf("DevMgr: bad packet (%u)\n", cast(uint)message.length);
}

int main()
{
	set_description("DevMgr");
	printf("This is DevMgr, I will be your hotplugger today\n");
	auto listener = new IPCListener;
	align(8) ubyte[4096] data;
	while (true)
	{
		cap_id from;
		cap_id[10] caps;
		size_t s = listener.recv(from, data, caps);
		if (s > 0) // (it doesn't wait yet)
			doPacket(from, data[0 .. s], caps);
	}
}

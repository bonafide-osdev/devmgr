//              ---- devmgr_classes.d ----
// this source code (making up part of the devmgr engine)
// is copyright 2006-2007 Scott Parlane, ALL RIGHTS RESERVED
// this code is covered by the BGL (BFOS Global License)

module devmgr_classes;

// (each has a file of its own)
public import bus : bus;
public import classname : classname;
public import device : device;
public import driver : driver, dsort, dv;
public import engine : engine;
import os.ipc : IPC;

enum TYPE { none, bus, type, subtype }

/// Everything that we know about. An id is a place in one of these, from 1
struct devmgr_system_c
{
	classname[string] classes;
	bus[] buses;
	driver[] drivers;
	device[] devices;
	engine[] engines;
}

__gshared devmgr_system_c devmgr_system;

/// Who starts drivers: the first to tell us about one
__gshared IPC loader;

/// What has this id (null if nothing does)
T find(T)(T[] all, uint id)
{
	return id >= 1 && id <= all.length ? all[id - 1] : null;
}

/// The class (or part of one) that has this name, if there is one
classname namedClass(const char[] name)
{
	foreach (c; devmgr_system.classes)
		if (c.name == name)
			return c;
	return null;
}

/// The class with this name (in parent, if it's part of one). It's added if there
/// isn't one yet
classname findClass(string name, classname parent = null)
{
	string key = parent is null ? name : parent.name ~ "/" ~ name;
	if (auto known = key in devmgr_system.classes)
		return *known;
	return devmgr_system.classes[key] = new classname(name, parent);
}

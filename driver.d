//              ---- driver.d ----
// this source code (making up part of the devmgr engine)
// is copyright 2007 ScottNZ LTD, ALL RIGHTS RESERVED
// this code is covered by the BGL (BFOS Global License)

module driver;

import classname : classname;
import devmgr_classes;
import os.ipc;

/// A driver, which loader told us about
class driver
{
	const uint id; // id assigned by DevMgr
	IPC ipc; // how to contact
	string name; // (for keeping devices during restart)
	TYPE type; // what it's a driver for
	classname devclass; // which class of devices (or part of one: subtype)

	this(uint id, IPC ipc, string name)
	{
		this.id = id;
		this.ipc = ipc;
		this.name = name;
	}

	/// The driver has said what it is. (subclass is null if it's for all of the class)
	void setInfo(string name, string className, string subclass)
	{
		this.name = name;
		devclass = findClass(className);
		type = TYPE.type;
		if (subclass !is null)
		{
			devclass = findClass(subclass, devclass);
			type = TYPE.subtype;
		}
	}
}

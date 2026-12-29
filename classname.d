//              ---- classname.d ----
// this source code (making up part of the devmgr engine)
// is copyright 2007 Scott Parlane, ALL RIGHTS RESERVED
// this code is covered by the BGL (BFOS Global License)

module classname;

import devmgr_mesgs;
import driver : driver;
import engine : engine;

/// A sort of device
class classname
{
	classname parent;
	string name;
	driver[] drivers; // those for it, or for part of it

	this(string name, classname parent = null)
	{
		this.name = name;
		this.parent = parent;
	}

	/// There's a driver for it
	void addDriver(driver d)
	{
		drivers ~= d;
		if (parent !is null)
			parent.addDriver(d);
	}

	/// Give an engine the first driver that no engine has. false: there isn't one
	bool giveFirstDriver(engine e, ref devmgr_find_class answer)
	{
		foreach (d; drivers)
			if (d.engineConnect(e, answer))
				return true;
		return false;
	}
}

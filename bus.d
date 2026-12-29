//              ---- bus.d ----
// this source code (making up part of the devmgr engine)
// is copyright 2007 Scott Parlane, ALL RIGHTS RESERVED
// this code is covered by the BGL (BFOS Global License)

module bus;

import driver : driver;

class bus
{
	const uint id; // id assigned by DevMgr
	const uint Did; // the driver's id for it
	string name;
	driver driv;
	bool here = true; // (false: its driver has ended, and hasn't found it again yet)

	this(uint id, uint Did, string name, driver driv)
	{
		this.id = id;
		this.Did = Did;
		this.name = name;
		this.driv = driv;
	}
}

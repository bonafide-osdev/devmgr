//              ---- classname.d ----
// this source code (making up part of the devmgr engine)
// is copyright 2007 ScottNZ LTD, ALL RIGHTS RESERVED
// this code is covered by the BGL (BFOS Global License)

module classname;

/// A sort of device
class classname
{
	classname parent;
	string name;

	this(string name, classname parent = null)
	{
		this.name = name;
		this.parent = parent;
	}
}

//              ---- main.c ----
// this source code (making up part of the devmgr engine)
// is copyright 2006 ScottNZ LTD, ALL RIGHTS RESERVED
// this code is covered by the BGL (BFOS Global License)

// we have serveral jobs but mostly
// we know all the device drivers
// we know all the devices

// this means we can:
//	provide hotplugging
//	share resources (with the auth engines help)
//	hand devices back in the (un)likely event of a driver failure

#include "os/os.h"
#include "extra/diag.h"

#include "devmgr_structs.h"

void entry(void){
	if(!init_structs()){
		return;
	}
	debug_printf("DEVMGR: started\n");
	
	while(1){
		yield(); // (there's nothing to do yet)
	}
}

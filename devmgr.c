//              ---- devmgr.c ----
// this source code (making up part of the devmgr engine)
// is copyright 2006 ScottNZ LTD, ALL RIGHTS RESERVED
// this code is covered by the BGL (BFOS Global License)

#include "os/os.h"
#include "stdlib.h"
#include "string.h"
#include "extra/diag.h"

#include "devmgr_structs.h"

struct d_system *d_system;

bool init_structs(void){
	d_system = malloc(sizeof(struct d_system));
	if(d_system == NULL){
		debug_printf("DEVMGR: d_system failed\n");
		return false;
	}
	memset(d_system, 0, sizeof(struct d_system)); // (nothing in it)
	return true;
}

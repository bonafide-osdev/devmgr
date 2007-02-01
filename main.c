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

#include "sys/os.h"
#include "stdlib.h"
#include "string.h"
#include "extra/diag.h"
#include "devmgr/devmgr.h"

#include "devmgr_structs.h"

// Deal with a packet, who it's from, and the caps that came with it
static void do_packet(cap_id from, char *data, size_t size, const cap_id *caps){
	devmgr_packet *dp = (devmgr_packet *)data;
	if(size < sizeof(devmgr_packet) || size - sizeof(devmgr_packet) < dp->data_length){
		debug_printf("DevMgr: bad packet (%u)\n", (unsigned)size);
		return;
	}
	switch(dp->type){
		case DEVMGR_ADD_DRIVER: {
			devmgr_add_driver *dad = (devmgr_add_driver *)dp->data;
			if(caps[0].id == 0 || dp->data_length < sizeof(devmgr_add_driver) || dad->driver < 0 || dp->data_length - sizeof(devmgr_add_driver) != (size_t)dad->driver + 1 || dad->name[dad->driver] != '\0'){
				debug_printf("DevMgr: bad driver\n");
				break;
			}
			debug_printf("DevMgr: We got a packet about %s, cap = 0x%x\n", dad->name, caps[0].id);
			if(!ipc_reply(caps[0], data, size, NULL, 0)){
				debug_printf("DevMgr: Couldn't talk to it\n");
			}
			break;
		}
		case DEVMGR_ADD_BUS: {
			devmgr_add_bus *dab = (devmgr_add_bus *)dp->data;
			if(dp->data_length != sizeof(devmgr_add_bus) || memchr(dab->name, '\0', sizeof(dab->name)) == NULL){
				debug_printf("DevMgr: bad bus\n");
				break;
			}
			dab->id = bus_add(dab->name);
			dab->id2 = driver_add(bus_class, dab->id, dab->name, from);
			debug_printf("DevMgr: we have a new bus driver for '%s', cap = 0x%x, ids = %u and %u\n", dab->name, from.id, dab->id, dab->id2);
			if(!ipc_reply(from, data, sizeof(devmgr_packet) + sizeof(devmgr_add_bus), NULL, 0)){
				debug_printf("DevMgr: Couldn't talk to it\n");
			}
			break;
		}
		case DEVMGR_BUS_ADD_DEVICE: {
			devmgr_bus_add_device *dbad = (devmgr_bus_add_device *)dp->data;
			if(dp->data_length != sizeof(devmgr_bus_add_device) || !check_drivid(dbad->busid, from)){
				debug_printf("DevMgr: bad device\n");
				break;
			}
			dbad->status = device_add(dbad->id, dbad->busid, dbad->status);
			debug_printf("DevMgr: completed adding device (0x%x) given id %u\n", dbad->id, dbad->status);
			bool added = (dbad->status != 0);
			u32 id = dbad->id;
			if(!ipc_reply(from, data, sizeof(devmgr_packet) + sizeof(devmgr_bus_add_device), NULL, 0)){
				debug_printf("DevMgr: Couldn't talk to it\n");
				break;
			}
			if(added){ // what is it ?
				devmgr_bus_get_info *dbgi = (devmgr_bus_get_info *)dp->data;
				dp->type = DEVMGR_BUS_GET_INFO;
				dp->data_length = sizeof(devmgr_bus_get_info);
				dbgi->id = id;
				dbgi->dit = devmgr_vendev;
				dbgi->len = 0;
				if(!ipc_reply(from, data, sizeof(devmgr_packet) + sizeof(devmgr_bus_get_info), NULL, 0)){
					debug_printf("DevMgr: Couldn't ask it\n");
				}
			}
			break;
		}
		case DEVMGR_BUS_GET_INFO: { // (the answer)
			devmgr_bus_get_info *dbgi = (devmgr_bus_get_info *)dp->data;
			if(dp->data_length != sizeof(devmgr_bus_get_info) + sizeof(devmgr_bus_get_info_part) || dbgi->len != 1){
				debug_printf("DevMgr: bad info\n");
				break;
			}
			debug_printf("DevMgr: 0x%x:%u was telling us its %u is %x:%x:%x\n", from.id, dbgi->id, dbgi->dit, (u32)dbgi->info[0].start, (u32)dbgi->info[0].length, (u32)dbgi->info[0].extra);
			break;
		}
		default:
			debug_printf("DevMgr: Packet is about 0x%x, from 0x%x, first cap = 0x%x\n", dp->type, from.id, caps[0].id);
			break;
	}
}

#define DATA_SIZE 4096
#define CAPS 10

int main(void){
	char *data = malloc(DATA_SIZE);
	if(!init_structs() || data == NULL){
		debug_printf("DevMgr: no memory\n");
		return 1;
	}
	debug_printf("This is DevMgr, I will be your hotplugger today\n");
	while(1){
		cap_id from = { CAP_ALL }; // (from anyone)
		cap_id caps[CAPS];
		memset(caps, 0, sizeof(caps)); // (those that don't come stay 0)
		size_t s = ipc_recv(&from, data, DATA_SIZE, caps, CAPS, true);
		if(s > 0){ // (it doesn't wait yet)
			do_packet(from, data, s, caps);
		}
	}
}

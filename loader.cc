#include "loader.h"
#include "os.h"

thread_num load_driver(const char * name) {
	// Assume that all drivers are already loaded
	// Should really use elfload
	thread_num result = {(pid_t)-1, (tid_t)-1};
	
	while (result.pid == (pid_t)-1)
		result = find_ipc_name(name);
	
	return result;
}

// SPDX-FileCopyrightText: 2026 António Sarmento
// SPDX-License-Identifier: Apache-2.0
//
// The HAL's channel to the KeyMint TA: one TEEC session, one invoke per request.

#include <stdint.h>
#include <string.h>
#include <tee_client_api.h>
#include <xdkm_ta.h>

static TEEC_Context ctx;
static TEEC_Session sess;
static int open_;

int xdkm_open(void)
{
	static const TEEC_UUID uuid = TA_XDKM_UUID;
	uint32_t origin;

	if (open_)
		return 0;
	if (TEEC_InitializeContext(NULL, &ctx) != TEEC_SUCCESS)
		return -1;
	if (TEEC_OpenSession(&ctx, &sess, &uuid, TEEC_LOGIN_PUBLIC, NULL, NULL,
			     &origin) != TEEC_SUCCESS) {
		TEEC_FinalizeContext(&ctx);
		return -1;
	}
	open_ = 1;
	return 0;
}

/* Drop a session whose TA died, so the next xdkm_open() starts it afresh. */
void xdkm_close(void)
{
	if (!open_)
		return;
	TEEC_CloseSession(&sess);
	TEEC_FinalizeContext(&ctx);
	open_ = 0;
}

/* Returns the TEE result; on success *rsp_len is the response size. */
uint32_t xdkm_call(uint32_t cmd, const uint8_t *req, size_t req_len,
		   uint8_t *rsp, size_t rsp_cap, size_t *rsp_len)
{
	TEEC_Operation op;
	uint32_t origin;
	TEEC_Result r;

	memset(&op, 0, sizeof(op));
	op.paramTypes = TEEC_PARAM_TYPES(TEEC_MEMREF_TEMP_INPUT,
					 rsp ? TEEC_MEMREF_TEMP_OUTPUT : TEEC_NONE,
					 TEEC_NONE, TEEC_NONE);
	op.params[0].tmpref.buffer = (void *)req;
	op.params[0].tmpref.size = req_len;
	if (rsp) {
		op.params[1].tmpref.buffer = rsp;
		op.params[1].tmpref.size = rsp_cap;
	}
	r = TEEC_InvokeCommand(&sess, cmd, &op, &origin);
	if (rsp_len)
		*rsp_len = rsp ? op.params[1].tmpref.size : 0;
	return r;
}

import XCTest
@testable import ZSmartHome

final class DoorParserTests: XCTestCase {
    func testParseDoorStatusClosedAssumed() {
        let status = DoorParser.parseDoorJSON(#"{"state":"closed","source":"assumed"}"#)
        XCTAssertEqual(status, DoorStatus(state: .closed, source: .assumed))
        XCTAssertEqual(status?.state.primaryCommand, "open")
        XCTAssertEqual(status?.state.primaryLabel, "Open Door")
        XCTAssertFalse(status?.state.isTransit ?? true)
    }

    func testParseDoorStatusOpeningSensor() {
        let status = DoorParser.parseDoorJSON(#"{"state":"OPENING","source":"SENSOR"}"#)
        XCTAssertEqual(status, DoorStatus(state: .opening, source: .sensor))
        XCTAssertTrue(status?.state.isTransit ?? false)
        XCTAssertEqual(status?.state.primaryCommand, "toggle")
    }

    func testParseDoorStatusFaultAndInvalid() {
        let fault = DoorParser.parseDoorJSON(#"{"state":"fault","source":"sensor"}"#)
        XCTAssertEqual(fault?.state, .fault)
        XCTAssertNil(DoorParser.parseDoorJSON(#"{"foo":"bar"}"#))
        XCTAssertNil(DoorParser.parseDoorJSON("not json"))
    }

    func testParseTelemetry() {
        let raw = #"{"hostname":"garage-9a97","ip":"10.0.0.15","uptime_ms":123456,"heap_free":6400,"stack_ok":true,"http_reqs":42,"ws_sessions":3}"#
        let tel = DoorParser.parseTelemetryJSON(raw)
        XCTAssertEqual(tel?.hostname, "garage-9a97")
        XCTAssertEqual(tel?.ip, "10.0.0.15")
        XCTAssertEqual(tel?.uptimeMs, 123456)
        XCTAssertEqual(tel?.heapFree, 6400)
        XCTAssertEqual(tel?.stackOk, true)
        XCTAssertEqual(tel?.httpReqs, 42)
        XCTAssertEqual(tel?.wsSessions, 3)
    }

    func testEndpointBuilderPreservesRawToken() {
        XCTAssertEqual(EndpointBuilder.cleanHost(" http://10.0.0.15/ "), "10.0.0.15")
        XCTAssertEqual(
            EndpointBuilder.commandURL(host: "10.0.0.15", token: "abc@123", cmd: "open")?.absoluteString,
            "http://10.0.0.15/api/door?t=abc@123&c=open"
        )
        XCTAssertEqual(
            EndpointBuilder.webSocketURL(host: "garage-9a97.local", token: "tok")?.absoluteString,
            "ws://garage-9a97.local/ws?t=tok"
        )
        XCTAssertEqual(
            EndpointBuilder.webSocketURL(host: "10.0.0.15", token: "")?.absoluteString,
            "ws://10.0.0.15/ws"
        )
    }
}

import assert from "node:assert/strict"
import test from "node:test"

import { configureHoneybadgerFilters, ignoreHoneybadgerNotice } from "../../app/javascript/honeybadger.js"

test("ignores an unhandled promise rejection with an empty object reason", () => {
  assert.equal(ignoreHoneybadgerNotice({
    name: "window.onunhandledrejection",
    message: "UnhandledPromiseRejectionWarning: {}"
  }), true)
})

test("ignores an unhandled promise rejection with no specified reason", () => {
  assert.equal(ignoreHoneybadgerNotice({
    name: "window.onunhandledrejection",
    message: "UnhandledPromiseRejectionWarning: Unspecified reason"
  }), true)
})

test("ignores CefSharp object binding promise rejections", () => {
  assert.equal(ignoreHoneybadgerNotice({
    name: "window.onunhandledrejection",
    message: "UnhandledPromiseRejectionWarning: Object Not Found Matching Id:2, MethodName:update, ParamCount:4"
  }), true)
  assert.equal(ignoreHoneybadgerNotice({
    name: "window.onunhandledrejection",
    message: "UnhandledPromiseRejectionWarning: Object Not Found Matching Id:15, MethodName:simulateEvent, ParamCount:2"
  }), true)
})

test("reports other object-not-found errors", () => {
  assert.equal(ignoreHoneybadgerNotice({
    name: "window.onunhandledrejection",
    message: "UnhandledPromiseRejectionWarning: Object Not Found Matching Id:2"
  }), false)
})

test("reports an unhandled promise rejection with actionable information", () => {
  assert.equal(ignoreHoneybadgerNotice({
    name: "window.onunhandledrejection",
    message: "UnhandledPromiseRejectionWarning: Failed to load availability"
  }), false)
})

test("ignores unhandled promise rejections raised by browser extensions", () => {
  assert.equal(ignoreHoneybadgerNotice({
    name: "window.onunhandledrejection",
    message: "UnhandledPromiseRejectionWarning: TypeError: Cannot read properties of undefined (reading 'M_ID')",
    stack: "TypeError: Cannot read properties of undefined (reading 'M_ID')\n    at Y (chrome-extension://extension-id/executors/200.js:1:761)"
  }), true)
})

test("reports application unhandled promise rejections even when the message mentions an extension", () => {
  assert.equal(ignoreHoneybadgerNotice({
    name: "window.onunhandledrejection",
    message: "UnhandledPromiseRejectionWarning: Extension API request failed",
    stack: "Error: Extension API request failed\n    at load (https://searchworks.stanford.edu/assets/application.js:1:100)"
  }), false)
})

test("does not ignore non-promise errors from browser extensions", () => {
  assert.equal(ignoreHoneybadgerNotice({
    name: "TypeError",
    message: "Cannot read properties of undefined",
    stack: "TypeError\n    at load (chrome-extension://extension-id/content.js:1:100)"
  }), false)
})

test("ignores Firefox dead object errors raised by privileged code", () => {
  assert.equal(ignoreHoneybadgerNotice({
    name: "TypeError",
    message: "can't access dead object",
    stack: "can't access dead object\n    at ? (unknown:0:0)"
  }), true)
})

test("ignores frameless script parse errors from engines that cannot parse the bundle", () => {
  assert.equal(ignoreHoneybadgerNotice({
    name: "SyntaxError",
    message: "Unexpected token .",
    stack: "SyntaxError: Unexpected token ."
  }), true)
})

test("ignores frameless script parse errors from HTML served in place of a script", () => {
  assert.equal(ignoreHoneybadgerNotice({
    name: "SyntaxError",
    message: "Unexpected token '<'",
    stack: "SyntaxError: Unexpected token '<'"
  }), true)
})

test("reports syntax errors that have stack frames", () => {
  assert.equal(ignoreHoneybadgerNotice({
    name: "SyntaxError",
    message: "Unexpected token '<', \"<!DOCTYPE \"... is not valid JSON",
    stack: "SyntaxError: Unexpected token '<'\n    at load (https://searchworks.stanford.edu/assets/searchworks4.js:1:100)"
  }), false)
})

test("reports other frameless syntax errors", () => {
  assert.equal(ignoreHoneybadgerNotice({
    name: "SyntaxError",
    message: "Invalid regular expression: missing /",
    stack: "SyntaxError: Invalid regular expression: missing /"
  }), false)
})

test("ignores Firefox NS_ERROR_NOT_INITIALIZED errors raised by reCAPTCHA", () => {
  assert.equal(ignoreHoneybadgerNotice({
    name: "NS_ERROR_NOT_INITIALIZED",
    message: "NS_ERROR_NOT_INITIALIZED: ",
    stack: "z<@https://www.gstatic.com/recaptcha/releases/0lEGiwO4Qwx5R9ArxUy0mBpf/recaptcha__en.js:459:273\n" +
      "K@https://www.gstatic.com/recaptcha/releases/0lEGiwO4Qwx5R9ArxUy0mBpf/recaptcha__en.js:380:276\n"
  }), true)
})

test("reports NS_ERROR_NOT_INITIALIZED errors raised by application code", () => {
  assert.equal(ignoreHoneybadgerNotice({
    name: "NS_ERROR_NOT_INITIALIZED",
    message: "NS_ERROR_NOT_INITIALIZED: ",
    stack: "load@https://searchworks.stanford.edu/assets/application.js:1:100\n"
  }), false)
})

test("continues to ignore Turnstile errors", () => {
  assert.equal(ignoreHoneybadgerNotice({ name: "TurnstileError", message: "Widget failed" }), true)
})

test("registers the notice filter with Honeybadger", () => {
  let filter
  const honeybadger = { beforeNotify(callback) { filter = callback } }

  configureHoneybadgerFilters(honeybadger)

  assert.equal(filter({
    name: "window.onunhandledrejection",
    message: "UnhandledPromiseRejectionWarning: {}"
  }), false)
  assert.equal(filter({ name: "TypeError", message: "Something broke" }), undefined)
})

test("adds the frontend error context to reported notices", () => {
  let filter
  const honeybadger = { beforeNotify(callback) { filter = callback } }
  globalThis.searchworksFrontendErrorContext = () => ({ asset_revision: "abc123" })

  try {
    configureHoneybadgerFilters(honeybadger)

    const notice = { name: "TypeError", message: "Something broke", context: { user: "x" } }
    filter(notice)

    assert.deepEqual(notice.context, { user: "x", asset_revision: "abc123" })
  } finally {
    delete globalThis.searchworksFrontendErrorContext
  }
})
